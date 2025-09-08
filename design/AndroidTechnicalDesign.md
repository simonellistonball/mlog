# Android Native Application - Technical Design Document

## Overview

This document outlines the technical implementation for the mLog native Android application, built with Kotlin and Jetpack Compose. The app delivers high-performance life logging with Material Design 3, deep Google ecosystem integration, guest-first architecture, and comprehensive accessibility support.

## Architecture Overview

### Technology Stack

**Core Framework:**
- Kotlin 1.9+ with Jetpack Compose for UI
- Coroutines and Flow for reactive programming
- Room with SQLite for local data persistence
- Retrofit with OkHttp for API communication
- Hilt for dependency injection

**Android-Specific Components:**
- Health Connect for health data integration
- Google Assistant Actions for voice commands
- WorkManager for background tasks
- DataStore for preferences
- Biometric authentication

**Third-Party Dependencies:**
- SQLCipher for guest data encryption
- ML Kit for on-device machine learning
- Lottie for animations
- Coil for image loading
- Timber for logging

## Project Structure

```
mLog-Android/
├── app/
│   ├── src/main/
│   │   ├── java/com/mlog/
│   │   │   ├── MLogApplication.kt
│   │   │   ├── MainActivity.kt
│   │   │   ├── core/
│   │   │   │   ├── data/
│   │   │   │   │   ├── database/
│   │   │   │   │   ├── network/
│   │   │   │   │   ├── repository/
│   │   │   │   │   └── preferences/
│   │   │   │   ├── domain/
│   │   │   │   │   ├── model/
│   │   │   │   │   ├── repository/
│   │   │   │   │   └── usecase/
│   │   │   │   ├── di/
│   │   │   │   └── utils/
│   │   │   ├── feature/
│   │   │   │   ├── guest/
│   │   │   │   │   ├── data/
│   │   │   │   │   ├── domain/
│   │   │   │   │   └── presentation/
│   │   │   │   ├── logging/
│   │   │   │   ├── analytics/
│   │   │   │   ├── settings/
│   │   │   │   └── onboarding/
│   │   │   ├── ui/
│   │   │   │   ├── theme/
│   │   │   │   ├── components/
│   │   │   │   └── navigation/
│   │   │   └── widget/
│   │   ├── res/
│   │   └── AndroidManifest.xml
│   ├── build.gradle.kts
├── wear/
├── gradle/
└── build.gradle.kts
```

## Guest Mode Architecture

### 1. Local Data Layer

**Database Schema:**
```kotlin
@Database(
    entities = [
        GuestSession::class,
        GuestMetric::class,
        GuestEntry::class
    ],
    version = 1,
    exportSchema = false
)
@TypeConverters(Converters::class)
abstract class GuestDatabase : RoomDatabase() {
    abstract fun guestDao(): GuestDao
    abstract fun metricDao(): GuestMetricDao
    abstract fun entryDao(): GuestEntryDao
}

@Entity(tableName = "guest_sessions")
data class GuestSession(
    @PrimaryKey val sessionId: String = UUID.randomUUID().toString(),
    val createdAt: Long = System.currentTimeMillis(),
    val lastAccessedAt: Long = System.currentTimeMillis(),
    val retentionDays: Int = 30
) {
    val expirationDate: Long
        get() = createdAt + TimeUnit.DAYS.toMillis(retentionDays.toLong())
    
    val daysUntilExpiration: Int
        get() = TimeUnit.MILLISECONDS.toDays(expirationDate - System.currentTimeMillis()).toInt()
}

@Entity(tableName = "guest_metrics")
data class GuestMetric(
    @PrimaryKey val id: String = UUID.randomUUID().toString(),
    val name: String,
    val type: MetricType,
    val configuration: String, // JSON serialized
    val icon: String,
    val color: String,
    val createdAt: Long = System.currentTimeMillis(),
    val isCustom: Boolean = false
)

@Entity(
    tableName = "guest_entries",
    foreignKeys = [
        ForeignKey(
            entity = GuestMetric::class,
            parentColumns = ["id"],
            childColumns = ["metricId"],
            onDelete = ForeignKey.CASCADE
        )
    ]
)
data class GuestEntry(
    @PrimaryKey val id: String = UUID.randomUUID().toString(),
    val metricId: String,
    val value: String, // JSON serialized value
    val loggedAt: Long,
    val createdAt: Long = System.currentTimeMillis()
)

enum class MetricType {
    NUMERIC, SCALE, BOOLEAN, TEXT, DURATION, PHOTO
}
```

**Repository Implementation:**
```kotlin
@Singleton
class GuestRepository @Inject constructor(
    private val guestDao: GuestDao,
    private val metricDao: GuestMetricDao,
    private val entryDao: GuestEntryDao,
    private val encryptionHelper: EncryptionHelper,
    private val preferencesDataStore: PreferencesDataStore
) {
    
    private val _currentSession = MutableStateFlow<GuestSession?>(null)
    val currentSession = _currentSession.asStateFlow()
    
    private val _metrics = MutableStateFlow<List<GuestMetric>>(emptyList())
    val metrics = _metrics.asStateFlow()
    
    init {
        initializeGuestSession()
    }
    
    private fun initializeGuestSession() {
        viewModelScope.launch {
            val existingSession = guestDao.getCurrentSession()
            if (existingSession?.isExpired() != false) {
                // Create new session
                val newSession = GuestSession()
                guestDao.insertSession(newSession)
                createDefaultMetrics()
                _currentSession.value = newSession
            } else {
                _currentSession.value = existingSession
                loadMetrics()
            }
        }
    }
    
    suspend fun createDefaultMetrics() {
        val defaultMetrics = listOf(
            GuestMetric(
                name = "Mood",
                type = MetricType.SCALE,
                configuration = ScaleConfiguration(1, 10).toJson(),
                icon = "mood",
                color = "#FF6B6B"
            ),
            GuestMetric(
                name = "Energy",
                type = MetricType.SCALE,
                configuration = ScaleConfiguration(1, 10).toJson(),
                icon = "bolt",
                color = "#4ECDC4"
            ),
            GuestMetric(
                name = "Water",
                type = MetricType.NUMERIC,
                configuration = NumericConfiguration("glasses", 0.0, 20.0).toJson(),
                icon = "water_drop",
                color = "#45B7D1"
            ),
            GuestMetric(
                name = "Sleep Quality",
                type = MetricType.SCALE,
                configuration = ScaleConfiguration(1, 10).toJson(),
                icon = "bedtime",
                color = "#9B59B6"
            ),
            GuestMetric(
                name = "Exercise",
                type = MetricType.BOOLEAN,
                configuration = BooleanConfiguration().toJson(),
                icon = "fitness_center",
                color = "#E74C3C"
            )
        )
        
        metricDao.insertAll(defaultMetrics)
        loadMetrics()
    }
    
    private suspend fun loadMetrics() {
        _metrics.value = metricDao.getAllMetrics()
    }
    
    suspend fun logEntry(metricId: String, value: Any) {
        val entry = GuestEntry(
            metricId = metricId,
            value = Json.encodeToString(value),
            loggedAt = System.currentTimeMillis()
        )
        
        entryDao.insert(entry)
        
        // Update last accessed time
        _currentSession.value?.let { session ->
            guestDao.updateLastAccessed(session.sessionId, System.currentTimeMillis())
        }
    }
    
    suspend fun getEntries(
        metricId: String? = null,
        limit: Int = 50,
        offset: Int = 0
    ): List<GuestEntry> {
        return if (metricId != null) {
            entryDao.getEntriesForMetric(metricId, limit, offset)
        } else {
            entryDao.getAllEntries(limit, offset)
        }
    }
    
    suspend fun performRetentionCleanup() {
        val cutoffTime = System.currentTimeMillis() - TimeUnit.DAYS.toMillis(30)
        entryDao.deleteEntriesOlderThan(cutoffTime)
        
        // Clean up expired sessions
        guestDao.deleteExpiredSessions()
    }
    
    suspend fun exportGuestData(): GuestDataExport {
        val session = _currentSession.value ?: throw IllegalStateException("No active session")
        val metrics = _metrics.value
        val entries = entryDao.getAllEntries()
        
        return GuestDataExport(
            session = session,
            metrics = metrics,
            entries = entries,
            exportedAt = System.currentTimeMillis()
        )
    }
    
    suspend fun clearAllData() {
        guestDao.deleteAllSessions()
        metricDao.deleteAllMetrics()
        entryDao.deleteAllEntries()
        _currentSession.value = null
        _metrics.value = emptyList()
    }
}

data class GuestDataExport(
    val session: GuestSession,
    val metrics: List<GuestMetric>,
    val entries: List<GuestEntry>,
    val exportedAt: Long
)
```

### 2. Jetpack Compose UI Implementation

**Guest Onboarding Flow:**
```kotlin
@Composable
fun GuestOnboardingScreen(
    onComplete: () -> Unit,
    modifier: Modifier = Modifier
) {
    val viewModel: GuestOnboardingViewModel = hiltViewModel()
    val uiState by viewModel.uiState.collectAsState()
    
    var currentStep by remember { mutableIntStateOf(0) }
    val totalSteps = 4
    
    Column(
        modifier = modifier
            .fillMaxSize()
            .padding(16.dp)
    ) {
        // Progress indicator
        LinearProgressIndicator(
            progress = { currentStep.toFloat() / (totalSteps - 1) },
            modifier = Modifier
                .fillMaxWidth()
                .padding(vertical = 16.dp),
            color = MaterialTheme.colorScheme.primary
        )
        
        // Step content
        AnimatedContent(
            targetState = currentStep,
            transitionSpec = {
                slideInHorizontally { it } togetherWith slideOutHorizontally { -it }
            },
            label = "step_transition"
        ) { step ->
            when (step) {
                0 -> WelcomeStep(
                    onNext = { currentStep++ }
                )
                1 -> MetricSelectionStep(
                    availableMetrics = uiState.availableMetrics,
                    selectedMetrics = uiState.selectedMetrics,
                    onMetricToggle = viewModel::toggleMetric,
                    onNext = { currentStep++ },
                    onBack = { currentStep-- }
                )
                2 -> FirstLogStep(
                    metrics = uiState.selectedMetrics,
                    onLogEntry = viewModel::logFirstEntry,
                    onNext = { currentStep++ },
                    onBack = { currentStep-- }
                )
                3 -> CompletionStep(
                    onComplete = {
                        viewModel.completeOnboarding()
                        onComplete()
                    },
                    onBack = { currentStep-- }
                )
            }
        }
    }
}

@Composable
fun MetricSelectionStep(
    availableMetrics: List<GuestMetric>,
    selectedMetrics: Set<String>,
    onMetricToggle: (String) -> Unit,
    onNext: () -> Unit,
    onBack: () -> Unit
) {
    Column(
        modifier = Modifier.fillMaxSize(),
        verticalArrangement = Arrangement.spacedBy(24.dp)
    ) {
        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Text(
                text = "Choose Your Metrics",
                style = MaterialTheme.typography.headlineMedium,
                fontWeight = FontWeight.Bold
            )
            
            Text(
                text = "Select 3-5 aspects of life you'd like to track",
                style = MaterialTheme.typography.bodyLarge,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
        }
        
        LazyVerticalGrid(
            columns = GridCells.Fixed(2),
            verticalArrangement = Arrangement.spacedBy(16.dp),
            horizontalArrangement = Arrangement.spacedBy(16.dp),
            modifier = Modifier.weight(1f)
        ) {
            items(availableMetrics) { metric ->
                MetricSelectionCard(
                    metric = metric,
                    isSelected = selectedMetrics.contains(metric.id),
                    onClick = { onMetricToggle(metric.id) }
                )
            }
        }
        
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween
        ) {
            TextButton(onClick = onBack) {
                Text("Back")
            }
            
            Button(
                onClick = onNext,
                enabled = selectedMetrics.size in 3..5
            ) {
                Text("Next")
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun MetricSelectionCard(
    metric: GuestMetric,
    isSelected: Boolean,
    onClick: () -> Unit,
    modifier: Modifier = Modifier
) {
    val color = Color(android.graphics.Color.parseColor(metric.color))
    
    Card(
        onClick = onClick,
        modifier = modifier
            .fillMaxWidth()
            .aspectRatio(1f),
        colors = CardDefaults.cardColors(
            containerColor = if (isSelected) {
                color.copy(alpha = 0.1f)
            } else {
                MaterialTheme.colorScheme.surface
            }
        ),
        border = if (isSelected) {
            BorderStroke(2.dp, color)
        } else null
    ) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(16.dp),
            verticalArrangement = Arrangement.Center,
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            Box(
                modifier = Modifier
                    .size(48.dp)
                    .background(
                        color = color.copy(alpha = 0.2f),
                        shape = CircleShape
                    ),
                contentAlignment = Alignment.Center
            ) {
                Icon(
                    painter = painterResource(id = getIconResource(metric.icon)),
                    contentDescription = null,
                    modifier = Modifier.size(24.dp),
                    tint = color
                )
            }
            
            Spacer(modifier = Modifier.height(12.dp))
            
            Text(
                text = metric.name,
                style = MaterialTheme.typography.bodyMedium,
                fontWeight = FontWeight.Medium,
                textAlign = TextAlign.Center,
                maxLines = 2,
                overflow = TextOverflow.Ellipsis
            )
        }
    }
}
```

**Quick Logging Interface:**
```kotlin
@Composable
fun QuickLogScreen(
    modifier: Modifier = Modifier,
    viewModel: QuickLogViewModel = hiltViewModel()
) {
    val uiState by viewModel.uiState.collectAsState()
    
    Column(modifier = modifier.fillMaxSize()) {
        // Tab row for different input methods
        TabRow(
            selectedTabIndex = uiState.selectedTab,
            modifier = Modifier.fillMaxWidth()
        ) {
            listOf("Quick Actions", "Voice", "Manual").forEachIndexed { index, title ->
                Tab(
                    selected = uiState.selectedTab == index,
                    onClick = { viewModel.selectTab(index) },
                    text = { Text(title) }
                )
            }
        }
        
        // Content based on selected tab
        when (uiState.selectedTab) {
            0 -> QuickActionGrid(
                metrics = uiState.metrics,
                onLogEntry = viewModel::logQuickEntry,
                modifier = Modifier.fillMaxSize()
            )
            1 -> VoiceInputScreen(
                onVoiceResult = viewModel::processVoiceInput,
                modifier = Modifier.fillMaxSize()
            )
            2 -> ManualEntryScreen(
                metrics = uiState.metrics,
                onLogEntry = viewModel::logManualEntry,
                modifier = Modifier.fillMaxSize()
            )
        }
    }
    
    // Show success animation overlay
    AnimatedVisibility(
        visible = uiState.showingSuccessAnimation,
        enter = scaleIn() + fadeIn(),
        exit = scaleOut() + fadeOut()
    ) {
        SuccessAnimationOverlay()
    }
}

@Composable
fun QuickActionGrid(
    metrics: List<GuestMetric>,
    onLogEntry: (String, Any) -> Unit,
    modifier: Modifier = Modifier
) {
    LazyVerticalGrid(
        columns = GridCells.Fixed(2),
        contentPadding = PaddingValues(16.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp),
        horizontalArrangement = Arrangement.spacedBy(16.dp),
        modifier = modifier
    ) {
        items(metrics) { metric ->
            QuickActionButton(
                metric = metric,
                onClick = {
                    val defaultValue = getDefaultValueForMetric(metric)
                    onLogEntry(metric.id, defaultValue)
                }
            )
        }
        
        // Add metric button (if less than 5 metrics)
        if (metrics.size < 5) {
            item {
                AddMetricButton(
                    onClick = { /* Navigate to metric creation */ }
                )
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun QuickActionButton(
    metric: GuestMetric,
    onClick: () -> Unit,
    modifier: Modifier = Modifier
) {
    val color = Color(android.graphics.Color.parseColor(metric.color))
    val interactionSource = remember { MutableInteractionSource() }
    val isPressed by interactionSource.collectIsPressedAsState()
    
    Card(
        onClick = onClick,
        modifier = modifier
            .fillMaxWidth()
            .aspectRatio(1f)
            .scale(if (isPressed) 0.95f else 1f),
        interactionSource = interactionSource,
        colors = CardDefaults.cardColors(
            containerColor = MaterialTheme.colorScheme.surface
        ),
        elevation = CardDefaults.cardElevation(
            defaultElevation = if (isPressed) 8.dp else 4.dp
        )
    ) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(16.dp),
            verticalArrangement = Arrangement.Center,
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            Box(
                modifier = Modifier
                    .size(60.dp)
                    .background(
                        color = color.copy(alpha = 0.2f),
                        shape = CircleShape
                    ),
                contentAlignment = Alignment.Center
            ) {
                Icon(
                    painter = painterResource(id = getIconResource(metric.icon)),
                    contentDescription = null,
                    modifier = Modifier.size(32.dp),
                    tint = color
                )
            }
            
            Spacer(modifier = Modifier.height(16.dp))
            
            Text(
                text = metric.name,
                style = MaterialTheme.typography.bodyLarge,
                fontWeight = FontWeight.Medium,
                textAlign = TextAlign.Center,
                maxLines = 2,
                overflow = TextOverflow.Ellipsis
            )
        }
    }
}
```

### 3. Voice Input Integration

**Google Speech-to-Text Service:**
```kotlin
@Singleton
class VoiceInputService @Inject constructor(
    private val context: Context,
    private val nlpProcessor: NaturalLanguageProcessor
) {
    private var speechRecognizer: SpeechRecognizer? = null
    private val _isListening = MutableStateFlow(false)
    val isListening = _isListening.asStateFlow()
    
    private val _transcript = MutableStateFlow("")
    val transcript = _transcript.asStateFlow()
    
    private val _isProcessing = MutableStateFlow(false)
    val isProcessing = _isProcessing.asStateFlow()
    
    fun startListening(
        onResult: (List<ParsedEntry>) -> Unit,
        onError: (String) -> Unit
    ) {
        if (!SpeechRecognizer.isRecognitionAvailable(context)) {
            onError("Speech recognition not available")
            return
        }
        
        speechRecognizer = SpeechRecognizer.createSpeechRecognizer(context).apply {
            setRecognitionListener(object : RecognitionListener {
                override fun onReadyForSpeech(params: Bundle?) {
                    _isListening.value = true
                }
                
                override fun onBeginningOfSpeech() {}
                
                override fun onRmsChanged(rmsdB: Float) {}
                
                override fun onBufferReceived(buffer: ByteArray?) {}
                
                override fun onEndOfSpeech() {
                    _isListening.value = false
                }
                
                override fun onError(error: Int) {
                    _isListening.value = false
                    onError(getErrorMessage(error))
                }
                
                override fun onResults(results: Bundle?) {
                    _isListening.value = false
                    
                    val matches = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                    val transcript = matches?.firstOrNull() ?: ""
                    
                    if (transcript.isNotBlank()) {
                        processTranscript(transcript, onResult, onError)
                    }
                }
                
                override fun onPartialResults(partialResults: Bundle?) {
                    val matches = partialResults?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                    _transcript.value = matches?.firstOrNull() ?: ""
                }
                
                override fun onEvent(eventType: Int, params: Bundle?) {}
            })
        }
        
        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, Locale.getDefault())
            putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
            putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
        }
        
        speechRecognizer?.startListening(intent)
    }
    
    fun stopListening() {
        speechRecognizer?.stopListening()
        speechRecognizer?.destroy()
        speechRecognizer = null
        _isListening.value = false
        _transcript.value = ""
    }
    
    private fun processTranscript(
        transcript: String,
        onResult: (List<ParsedEntry>) -> Unit,
        onError: (String) -> Unit
    ) {
        _isProcessing.value = true
        
        CoroutineScope(Dispatchers.IO).launch {
            try {
                val parsedEntries = nlpProcessor.parseVoiceInput(transcript)
                
                withContext(Dispatchers.Main) {
                    _isProcessing.value = false
                    onResult(parsedEntries)
                }
            } catch (e: Exception) {
                withContext(Dispatchers.Main) {
                    _isProcessing.value = false
                    onError("Failed to process voice input: ${e.message}")
                }
            }
        }
    }
    
    private fun getErrorMessage(error: Int): String {
        return when (error) {
            SpeechRecognizer.ERROR_AUDIO -> "Audio recording error"
            SpeechRecognizer.ERROR_CLIENT -> "Client side error"
            SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> "Insufficient permissions"
            SpeechRecognizer.ERROR_NETWORK -> "Network error"
            SpeechRecognizer.ERROR_NETWORK_TIMEOUT -> "Network timeout"
            SpeechRecognizer.ERROR_NO_MATCH -> "No speech input detected"
            SpeechRecognizer.ERROR_RECOGNIZER_BUSY -> "Recognition service busy"
            SpeechRecognizer.ERROR_SERVER -> "Server error"
            SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> "No speech input"
            else -> "Unknown error occurred"
        }
    }
}

@Singleton
class NaturalLanguageProcessor @Inject constructor() {
    
    data class ParsedEntry(
        val metricName: String,
        val value: Any,
        val confidence: Float
    )
    
    suspend fun parseVoiceInput(text: String): List<ParsedEntry> {
        val entries = mutableListOf<ParsedEntry>()
        val lowercaseText = text.lowercase()
        
        // Mood patterns
        extractMoodValue(lowercaseText)?.let { (value, confidence) ->
            entries.add(ParsedEntry("mood", value, confidence))
        }
        
        // Water patterns
        extractWaterValue(lowercaseText)?.let { (value, confidence) ->
            entries.add(ParsedEntry("water", value, confidence))
        }
        
        // Energy patterns
        extractEnergyValue(lowercaseText)?.let { (value, confidence) ->
            entries.add(ParsedEntry("energy", value, confidence))
        }
        
        // Exercise patterns
        extractExerciseValue(lowercaseText)?.let { (value, confidence) ->
            entries.add(ParsedEntry("exercise", value, confidence))
        }
        
        // Sleep quality patterns
        extractSleepQualityValue(lowercaseText)?.let { (value, confidence) ->
            entries.add(ParsedEntry("sleep quality", value, confidence))
        }
        
        return entries
    }
    
    private fun extractMoodValue(text: String): Pair<Int, Float>? {
        val patterns = listOf(
            Regex("""mood\s+(?:is\s+)?(\d+)"""),
            Regex("""feeling\s+(\d+)"""),
            Regex("""(\d+)\s+out\s+of\s+10"""),
            Regex("""mood\s+(\d+)/10""")
        )
        
        for (pattern in patterns) {
            pattern.find(text)?.let { match ->
                val value = match.groupValues[1].toIntOrNull()
                if (value != null && value in 1..10) {
                    return value to 0.9f
                }
            }
        }
        
        // Emotion word mapping
        val emotionMap = mapOf(
            "terrible" to 1, "awful" to 2, "bad" to 3, "poor" to 3,
            "okay" to 5, "alright" to 5, "fine" to 5,
            "good" to 7, "great" to 8, "excellent" to 9, "amazing" to 9, "fantastic" to 10
        )
        
        for ((emotion, value) in emotionMap) {
            if (text.contains(emotion)) {
                return value to 0.7f
            }
        }
        
        return null
    }
    
    private fun extractWaterValue(text: String): Pair<Int, Float>? {
        val patterns = listOf(
            Regex("""(\d+)\s+(?:glasses?|cups?)\s+(?:of\s+)?water"""),
            Regex("""water\s+(\d+)"""),
            Regex("""drank\s+(\d+)""")
        )
        
        for (pattern in patterns) {
            pattern.find(text)?.let { match ->
                val value = match.groupValues[1].toIntOrNull()
                if (value != null && value in 0..20) {
                    return value to 0.8f
                }
            }
        }
        
        return null
    }
    
    private fun extractEnergyValue(text: String): Pair<Int, Float>? {
        val patterns = listOf(
            Regex("""energy\s+(?:is\s+|level\s+)?(\d+)"""),
            Regex("""feeling\s+(\d+)\s+energy"""),
            Regex("""energy\s+(\d+)/10""")
        )
        
        for (pattern in patterns) {
            pattern.find(text)?.let { match ->
                val value = match.groupValues[1].toIntOrNull()
                if (value != null && value in 1..10) {
                    return value to 0.8f
                }
            }
        }
        
        // Energy descriptors
        val energyMap = mapOf(
            "exhausted" to 1, "drained" to 2, "tired" to 3, "low" to 3,
            "moderate" to 5, "normal" to 5,
            "energetic" to 8, "high" to 8, "pumped" to 9, "wired" to 10
        )
        
        for ((descriptor, value) in energyMap) {
            if (text.contains(descriptor)) {
                return value to 0.6f
            }
        }
        
        return null
    }
    
    private fun extractExerciseValue(text: String): Pair<Boolean, Float>? {
        val positivePatterns = listOf(
            "exercised", "worked out", "went to gym", "did exercise", "trained"
        )
        
        val negativePatterns = listOf(
            "no exercise", "didn't exercise", "skipped workout", "no gym"
        )
        
        for (pattern in positivePatterns) {
            if (text.contains(pattern)) {
                return true to 0.8f
            }
        }
        
        for (pattern in negativePatterns) {
            if (text.contains(pattern)) {
                return false to 0.8f
            }
        }
        
        return null
    }
    
    private fun extractSleepQualityValue(text: String): Pair<Int, Float>? {
        val patterns = listOf(
            Regex("""sleep\s+(?:quality\s+)?(?:was\s+)?(\d+)"""),
            Regex("""slept\s+(?:quality\s+)?(\d+)"""),
            Regex("""sleep\s+(\d+)/10""")
        )
        
        for (pattern in patterns) {
            pattern.find(text)?.let { match ->
                val value = match.groupValues[1].toIntOrNull()
                if (value != null && value in 1..10) {
                    return value to 0.8f
                }
            }
        }
        
        // Sleep quality descriptors
        val sleepMap = mapOf(
            "terrible" to 1, "awful" to 2, "poor" to 3, "bad" to 3,
            "okay" to 5, "decent" to 5, "fine" to 5,
            "good" to 7, "great" to 8, "excellent" to 9, "perfect" to 10
        )
        
        for ((descriptor, value) in sleepMap) {
            if (text.contains("sleep") && text.contains(descriptor)) {
                return value to 0.7f
            }
        }
        
        return null
    }
}
```

### 4. Widget Implementation

**App Widgets with Material You:**
```kotlin
@TargetApi(Build.VERSION_CODES.S)
class QuickLogAppWidget : GlanceAppWidget() {
    
    override suspend fun provideGlance(context: Context, id: GlanceId) {
        provideContent {
            QuickLogWidgetContent()
        }
    }
    
    @Composable
    private fun QuickLogWidgetContent() {
        val context = LocalContext.current
        val guestMetrics by getGuestMetrics(context).collectAsState(initial = emptyList())
        
        GlanceTheme {
            when (LocalSize.current) {
                QuickLogWidgetSizes.Small -> SmallQuickLogWidget(guestMetrics)
                QuickLogWidgetSizes.Medium -> MediumQuickLogWidget(guestMetrics)
                QuickLogWidgetSizes.Large -> LargeQuickLogWidget(guestMetrics)
            }
        }
    }
}

@Composable
private fun SmallQuickLogWidget(metrics: List<GuestMetric>) {
    if (metrics.isNotEmpty()) {
        val firstMetric = metrics.first()
        
        Box(
            modifier = GlanceModifier
                .fillMaxSize()
                .background(GlanceTheme.colors.surface)
                .cornerRadius(16.dp)
                .clickable(
                    actionRunCallback<LogEntryAction>(
                        parameters = actionParametersOf(
                            LogEntryAction.MetricIdKey to firstMetric.id,
                            LogEntryAction.DefaultValueKey to getDefaultValue(firstMetric).toString()
                        )
                    )
                ),
            contentAlignment = Alignment.Center
        ) {
            Column(
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Icon(
                    provider = ImageProvider(getIconResource(firstMetric.icon)),
                    contentDescription = firstMetric.name,
                    modifier = GlanceModifier.size(32.dp),
                    tint = ColorProvider(Color(android.graphics.Color.parseColor(firstMetric.color)))
                )
                
                Spacer(modifier = GlanceModifier.height(8.dp))
                
                Text(
                    text = firstMetric.name,
                    style = TextStyle(
                        fontSize = 12.sp,
                        fontWeight = FontWeight.Medium
                    ),
                    maxLines = 1
                )
                
                Text(
                    text = "Tap to Log",
                    style = TextStyle(
                        fontSize = 10.sp,
                        color = GlanceTheme.colors.onSurfaceVariant
                    )
                )
            }
        }
    } else {
        NoMetricsWidget()
    }
}

@Composable
private fun MediumQuickLogWidget(metrics: List<GuestMetric>) {
    Column(
        modifier = GlanceModifier
            .fillMaxSize()
            .background(GlanceTheme.colors.surface)
            .cornerRadius(16.dp)
            .padding(16.dp)
    ) {
        Text(
            text = "Quick Log",
            style = TextStyle(
                fontSize = 16.sp,
                fontWeight = FontWeight.Bold
            )
        )
        
        Spacer(modifier = GlanceModifier.height(12.dp))
        
        LazyVerticalGrid(
            gridCells = GridCells.Fixed(2),
            modifier = GlanceModifier.fillMaxSize()
        ) {
            items(metrics.take(4)) { metric ->
                MetricQuickActionButton(
                    metric = metric,
                    modifier = GlanceModifier.padding(4.dp)
                )
            }
        }
    }
}

@Composable
private fun MetricQuickActionButton(
    metric: GuestMetric,
    modifier: GlanceModifier = GlanceModifier
) {
    Box(
        modifier = modifier
            .fillMaxWidth()
            .background(
                color = ColorProvider(Color(android.graphics.Color.parseColor(metric.color)).copy(alpha = 0.1f)),
                shape = RoundedCornerShape(12.dp)
            )
            .clickable(
                actionRunCallback<LogEntryAction>(
                    parameters = actionParametersOf(
                        LogEntryAction.MetricIdKey to metric.id,
                        LogEntryAction.DefaultValueKey to getDefaultValue(metric).toString()
                    )
                )
            )
            .padding(12.dp),
        contentAlignment = Alignment.Center
    ) {
        Column(
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            Icon(
                provider = ImageProvider(getIconResource(metric.icon)),
                contentDescription = null,
                modifier = GlanceModifier.size(24.dp),
                tint = ColorProvider(Color(android.graphics.Color.parseColor(metric.color)))
            )
            
            Spacer(modifier = GlanceModifier.height(6.dp))
            
            Text(
                text = metric.name,
                style = TextStyle(
                    fontSize = 10.sp,
                    fontWeight = FontWeight.Medium
                ),
                maxLines = 1
            )
        }
    }
}

class LogEntryAction : ActionCallback {
    companion object {
        val MetricIdKey = ActionParameters.Key<String>("metric_id")
        val DefaultValueKey = ActionParameters.Key<String>("default_value")
    }
    
    override suspend fun onAction(
        context: Context,
        glanceId: GlanceId,
        parameters: ActionParameters
    ) {
        val metricId = parameters[MetricIdKey] ?: return
        val defaultValue = parameters[DefaultValueKey] ?: return
        
        // Log entry through repository
        val guestRepository = DaggerAppComponent.create().guestRepository()
        guestRepository.logEntry(metricId, defaultValue)
        
        // Show toast confirmation
        withContext(Dispatchers.Main) {
            Toast.makeText(context, "Entry logged successfully!", Toast.LENGTH_SHORT).show()
        }
        
        // Update widget
        QuickLogAppWidget().updateAll(context)
        
        // Send haptic feedback
        val vibrator = context.getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            vibrator.vibrate(VibrationEffect.createOneShot(50, VibrationEffect.DEFAULT_AMPLITUDE))
        } else {
            vibrator.vibrate(50)
        }
    }
}

object QuickLogWidgetSizes {
    val Small = DpSize(100.dp, 100.dp)
    val Medium = DpSize(200.dp, 100.dp)
    val Large = DpSize(200.dp, 200.dp)
}

class QuickLogAppWidgetProvider : GlanceAppWidgetReceiver() {
    override val glanceAppWidget: GlanceAppWidget = QuickLogAppWidget()
}
```

### 5. Google Assistant Integration

**Assistant Actions:**
```kotlin
class MLogAssistantService : Service() {
    
    private lateinit var assistantActionsService: AssistantActionsService
    
    override fun onCreate() {
        super.onCreate()
        assistantActionsService = AssistantActionsService()
    }
    
    override fun onBind(intent: Intent?): IBinder? {
        return assistantActionsService
    }
    
    inner class AssistantActionsService : Binder() {
        
        fun handleLogMetricAction(parameters: Bundle): Boolean {
            val metricName = parameters.getString("metric_name")
            val value = parameters.getString("value")
            
            if (metricName != null && value != null) {
                CoroutineScope(Dispatchers.IO).launch {
                    try {
                        logMetricEntry(metricName, value)
                        
                        // Send success response back to Assistant
                        sendAssistantResponse("Successfully logged $metricName as $value")
                        
                    } catch (e: Exception) {
                        sendAssistantResponse("Failed to log entry: ${e.message}")
                    }
                }
                return true
            }
            
            return false
        }
        
        fun handleGetMetricAction(parameters: Bundle): Boolean {
            val metricName = parameters.getString("metric_name")
            val timeframe = parameters.getString("timeframe", "today")
            
            if (metricName != null) {
                CoroutineScope(Dispatchers.IO).launch {
                    try {
                        val stats = getMetricStats(metricName, timeframe)
                        sendAssistantResponse(stats)
                    } catch (e: Exception) {
                        sendAssistantResponse("Couldn't retrieve $metricName data")
                    }
                }
                return true
            }
            
            return false
        }
        
        private suspend fun logMetricEntry(metricName: String, value: String) {
            val guestRepository = DaggerAppComponent.create().guestRepository()
            val nlpProcessor = NaturalLanguageProcessor()
            
            // Parse the value based on metric type
            val parsedEntries = nlpProcessor.parseVoiceInput("$metricName $value")
            
            for (entry in parsedEntries) {
                val metric = guestRepository.metrics.value.find { 
                    it.name.lowercase() == entry.metricName.lowercase() 
                }
                
                if (metric != null) {
                    guestRepository.logEntry(metric.id, entry.value)
                }
            }
        }
        
        private suspend fun getMetricStats(metricName: String, timeframe: String): String {
            val guestRepository = DaggerAppComponent.create().guestRepository()
            
            val metric = guestRepository.metrics.value.find {
                it.name.lowercase() == metricName.lowercase()
            } ?: return "Metric $metricName not found"
            
            val entries = guestRepository.getEntries(
                metricId = metric.id,
                limit = when (timeframe) {
                    "today" -> 10
                    "week" -> 50
                    "month" -> 200
                    else -> 10
                }
            )
            
            if (entries.isEmpty()) {
                return "No entries found for $metricName $timeframe"
            }
            
            return when (metric.type) {
                MetricType.SCALE, MetricType.NUMERIC -> {
                    val values = entries.map { Json.decodeFromString<Double>(it.value) }
                    val average = values.average()
                    val latest = values.first()
                    "Your $metricName $timeframe: latest is $latest, average is ${String.format("%.1f", average)}"
                }
                MetricType.BOOLEAN -> {
                    val count = entries.count { Json.decodeFromString<Boolean>(it.value) }
                    "$metricName was logged $count times $timeframe"
                }
                else -> {
                    "You have ${entries.size} $metricName entries $timeframe"
                }
            }
        }
        
        private fun sendAssistantResponse(message: String) {
            // Implementation depends on specific Assistant integration method
            // This could involve broadcasting an intent or calling a callback
        }
    }
}
```

**Assistant Actions Shortcuts:**
```xml
<!-- res/xml/shortcuts.xml -->
<shortcuts xmlns:android="http://schemas.android.com/apk/res/android">
    <capability android:name="actions.intent.LOG_METRIC">
        <intent
            android:targetPackage="com.mlog.app"
            android:targetClass="com.mlog.app.assistant.LogMetricActivity">
            <parameter
                android:name="metric_name"
                android:key="metric_name" />
            <parameter
                android:name="value"
                android:key="value" />
        </intent>
        
        <inline-inventory>
            <entity-set android:entitySetId="MetricEntitySet">
                <entity
                    android:identifier="mood"
                    android:name="mood">
                    <synonym android:name="mood" />
                    <synonym android:name="feeling" />
                </entity>
                <entity
                    android:identifier="energy"
                    android:name="energy">
                    <synonym android:name="energy" />
                    <synonym android:name="energy level" />
                </entity>
                <entity
                    android:identifier="water"
                    android:name="water">
                    <synonym android:name="water" />
                    <synonym android:name="hydration" />
                </entity>
            </entity-set>
        </inline-inventory>
    </capability>
    
    <capability android:name="actions.intent.GET_METRIC">
        <intent
            android:targetPackage="com.mlog.app"
            android:targetClass="com.mlog.app.assistant.GetMetricActivity">
            <parameter
                android:name="metric_name"
                android:key="metric_name" />
            <parameter
                android:name="timeframe"
                android:key="timeframe" />
        </intent>
    </capability>
</shortcuts>
```

### 6. Data Migration System

**Guest to User Migration:**
```kotlin
@Singleton
class DataMigrationService @Inject constructor(
    private val guestRepository: GuestRepository,
    private val userRepository: UserRepository,
    private val cloudSyncService: CloudSyncService
) {
    
    private val _migrationState = MutableStateFlow(MigrationState.Idle)
    val migrationState = _migrationState.asStateFlow()
    
    sealed class MigrationState {
        object Idle : MigrationState()
        object Preparing : MigrationState()
        data class InProgress(val progress: Float, val currentStep: String) : MigrationState()
        object Completed : MigrationState()
        data class Failed(val error: Throwable) : MigrationState()
    }
    
    suspend fun migrateGuestDataToUserAccount(userId: String): Result<Unit> = withContext(Dispatchers.IO) {
        try {
            _migrationState.value = MigrationState.Preparing
            
            // Step 1: Export guest data
            updateProgress(0.1f, "Preparing guest data...")
            val guestData = guestRepository.exportGuestData()
            
            // Step 2: Convert metrics
            updateProgress(0.3f, "Converting metrics...")
            val metricIdMap = mutableMapOf<String, String>()
            
            for (guestMetric in guestData.metrics) {
                val userMetric = UserMetric(
                    name = guestMetric.name,
                    type = guestMetric.type,
                    configuration = guestMetric.configuration,
                    icon = guestMetric.icon,
                    color = guestMetric.color,
                    userId = userId,
                    createdAt = guestMetric.createdAt
                )
                
                val savedMetric = userRepository.insertMetric(userMetric)
                metricIdMap[guestMetric.id] = savedMetric.id
            }
            
            // Step 3: Convert entries in batches
            updateProgress(0.5f, "Converting entries...")
            val batchSize = 100
            val entryBatches = guestData.entries.chunked(batchSize)
            
            entryBatches.forEachIndexed { index, batch ->
                val userEntries = batch.mapNotNull { guestEntry ->
                    val newMetricId = metricIdMap[guestEntry.metricId]
                    if (newMetricId != null) {
                        UserEntry(
                            metricId = newMetricId,
                            value = guestEntry.value,
                            loggedAt = guestEntry.loggedAt,
                            createdAt = guestEntry.createdAt,
                            userId = userId
                        )
                    } else null
                }
                
                userRepository.insertEntries(userEntries)
                
                val batchProgress = 0.5f + (0.3f * (index + 1) / entryBatches.size)
                updateProgress(batchProgress, "Converting entries... ${index + 1}/${entryBatches.size}")
            }
            
            // Step 4: Sync to cloud
            updateProgress(0.8f, "Syncing to cloud...")
            cloudSyncService.performInitialSync(userId)
            
            // Step 5: Clean up guest data
            updateProgress(0.95f, "Cleaning up...")
            guestRepository.clearAllData()
            
            // Step 6: Mark migration as complete
            updateProgress(1.0f, "Completed!")
            saveUserPreference("migration_completed", true)
            saveUserPreference("migration_date", System.currentTimeMillis())
            
            _migrationState.value = MigrationState.Completed
            
            Result.success(Unit)
            
        } catch (e: Exception) {
            _migrationState.value = MigrationState.Failed(e)
            Result.failure(e)
        }
    }
    
    private fun updateProgress(progress: Float, step: String) {
        _migrationState.value = MigrationState.InProgress(progress, step)
    }
    
    private suspend fun saveUserPreference(key: String, value: Any) {
        // Save to DataStore preferences
    }
}

@Composable
fun DataMigrationDialog(
    onMigrationComplete: () -> Unit,
    onDismiss: () -> Unit,
    viewModel: DataMigrationViewModel = hiltViewModel()
) {
    val migrationState by viewModel.migrationState.collectAsState()
    
    AlertDialog(
        onDismissRequest = { 
            if (migrationState is MigrationState.Idle || migrationState is MigrationState.Completed) {
                onDismiss()
            }
        },
        title = {
            Text("Migrating Your Data")
        },
        text = {
            Column {
                when (val state = migrationState) {
                    is MigrationState.Idle -> {
                        Text("Ready to migrate your guest data to your new account.")
                    }
                    is MigrationState.Preparing -> {
                        Text("Preparing migration...")
                        Spacer(modifier = Modifier.height(16.dp))
                        LinearProgressIndicator()
                    }
                    is MigrationState.InProgress -> {
                        Text(state.currentStep)
                        Spacer(modifier = Modifier.height(16.dp))
                        LinearProgressIndicator(progress = { state.progress })
                        Spacer(modifier = Modifier.height(8.dp))
                        Text(
                            text = "${(state.progress * 100).toInt()}%",
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                    }
                    is MigrationState.Completed -> {
                        Column(
                            horizontalAlignment = Alignment.CenterHorizontally
                        ) {
                            Icon(
                                imageVector = Icons.Default.CheckCircle,
                                contentDescription = null,
                                modifier = Modifier.size(48.dp),
                                tint = MaterialTheme.colorScheme.primary
                            )
                            Spacer(modifier = Modifier.height(16.dp))
                            Text(
                                text = "Migration completed successfully!",
                                textAlign = TextAlign.Center
                            )
                        }
                    }
                    is MigrationState.Failed -> {
                        Column(
                            horizontalAlignment = Alignment.CenterHorizontally
                        ) {
                            Icon(
                                imageVector = Icons.Default.Error,
                                contentDescription = null,
                                modifier = Modifier.size(48.dp),
                                tint = MaterialTheme.colorScheme.error
                            )
                            Spacer(modifier = Modifier.height(16.dp))
                            Text(
                                text = "Migration failed: ${state.error.message}",
                                textAlign = TextAlign.Center,
                                color = MaterialTheme.colorScheme.error
                            )
                        }
                    }
                }
            }
        },
        confirmButton = {
            when (migrationState) {
                is MigrationState.Idle -> {
                    Button(onClick = { viewModel.startMigration() }) {
                        Text("Start Migration")
                    }
                }
                is MigrationState.Completed -> {
                    Button(onClick = onMigrationComplete) {
                        Text("Continue")
                    }
                }
                is MigrationState.Failed -> {
                    Button(onClick = { viewModel.retryMigration() }) {
                        Text("Retry")
                    }
                }
                else -> {
                    // Show nothing during migration
                }
            }
        },
        dismissButton = {
            if (migrationState is MigrationState.Idle || migrationState is MigrationState.Failed) {
                TextButton(onClick = onDismiss) {
                    Text("Cancel")
                }
            }
        }
    )
}
```

### 7. Performance Optimization

**Memory and Battery Optimization:**
```kotlin
@Singleton
class PerformanceOptimizer @Inject constructor(
    private val context: Context
) {
    
    private var memoryCache: LruCache<String, Any>? = null
    private var lowMemoryMode = false
    
    init {
        setupMemoryManagement()
        setupBatteryOptimization()
    }
    
    private fun setupMemoryManagement() {
        // Initialize memory cache
        val maxMemory = (Runtime.getRuntime().maxMemory() / 1024).toInt()
        val cacheSize = maxMemory / 8 // Use 1/8th of available memory
        
        memoryCache = object : LruCache<String, Any>(cacheSize) {
            override fun sizeOf(key: String, value: Any): Int {
                return when (value) {
                    is Bitmap -> value.byteCount / 1024
                    is String -> value.length
                    else -> 1
                }
            }
        }
        
        // Register memory warning listener
        context.registerComponentCallbacks(object : ComponentCallbacks2 {
            override fun onConfigurationChanged(newConfig: Configuration) {}
            
            override fun onLowMemory() {
                handleLowMemory()
            }
            
            override fun onTrimMemory(level: Int) {
                when (level) {
                    ComponentCallbacks2.TRIM_MEMORY_RUNNING_MODERATE,
                    ComponentCallbacks2.TRIM_MEMORY_RUNNING_LOW,
                    ComponentCallbacks2.TRIM_MEMORY_RUNNING_CRITICAL -> {
                        handleLowMemory()
                    }
                }
            }
        })
    }
    
    private fun handleLowMemory() {
        lowMemoryMode = true
        
        // Clear memory cache
        memoryCache?.evictAll()
        
        // Reduce animation frame rates
        setAnimationScale(0.5f)
        
        // Limit background processing
        WorkManager.getInstance(context).cancelAllWorkByTag("non_essential")
        
        // Force garbage collection
        System.gc()
        
        // Reset low memory mode after delay
        Handler(Looper.getMainLooper()).postDelayed({
            lowMemoryMode = false
            setAnimationScale(1.0f)
        }, 30_000) // 30 seconds
    }
    
    private fun setupBatteryOptimization() {
        val powerManager = context.getSystemService(Context.POWER_SERVICE) as PowerManager
        
        // Monitor battery level
        val batteryFilter = IntentFilter(Intent.ACTION_BATTERY_CHANGED)
        context.registerReceiver(object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                val level = intent?.getIntExtra(BatteryManager.EXTRA_LEVEL, -1) ?: -1
                val scale = intent?.getIntExtra(BatteryManager.EXTRA_SCALE, -1) ?: -1
                
                if (level >= 0 && scale > 0) {
                    val batteryPct = (level.toFloat() / scale.toFloat()) * 100
                    handleBatteryLevel(batteryPct, powerManager.isPowerSaveMode)
                }
            }
        }, batteryFilter)
    }
    
    private fun handleBatteryLevel(batteryPct: Float, isPowerSaveMode: Boolean) {
        if (batteryPct < 15 || isPowerSaveMode) {
            enableBatterySavingMode()
        } else {
            disableBatterySavingMode()
        }
    }
    
    private fun enableBatterySavingMode() {
        // Reduce sync frequency
        val workRequest = PeriodicWorkRequestBuilder<SyncWorker>(30, TimeUnit.MINUTES)
            .setConstraints(
                Constraints.Builder()
                    .setRequiredNetworkType(NetworkType.CONNECTED)
                    .setRequiresBatteryNotLow(true)
                    .build()
            )
            .build()
        
        WorkManager.getInstance(context).enqueueUniquePeriodicWork(
            "battery_optimized_sync",
            ExistingPeriodicWorkPolicy.REPLACE,
            workRequest
        )
        
        // Reduce animation complexity
        setAnimationScale(0.7f)
        
        // Disable non-essential features
        PreferencesHelper.setBatterySavingMode(context, true)
    }
    
    private fun disableBatterySavingMode() {
        // Resume normal sync frequency
        val workRequest = PeriodicWorkRequestBuilder<SyncWorker>(15, TimeUnit.MINUTES)
            .setConstraints(
                Constraints.Builder()
                    .setRequiredNetworkType(NetworkType.CONNECTED)
                    .build()
            )
            .build()
        
        WorkManager.getInstance(context).enqueueUniquePeriodicWork(
            "normal_sync",
            ExistingPeriodicWorkPolicy.REPLACE,
            workRequest
        )
        
        // Resume normal animations
        setAnimationScale(1.0f)
        
        // Enable all features
        PreferencesHelper.setBatterySavingMode(context, false)
    }
    
    private fun setAnimationScale(scale: Float) {
        try {
            Settings.Global.putFloat(
                context.contentResolver,
                Settings.Global.ANIMATOR_DURATION_SCALE,
                scale
            )
        } catch (e: SecurityException) {
            // Handle case where app doesn't have permission
        }
    }
}

// Image loading optimization with Coil
@Singleton
class ImageLoader @Inject constructor(
    @ApplicationContext private val context: Context
) {
    
    val coilImageLoader = ImageLoader.Builder(context)
        .memoryCache {
            MemoryCache.Builder(context)
                .maxSizePercent(0.25) // Use 25% of app's available memory
                .build()
        }
        .diskCache {
            DiskCache.Builder()
                .directory(context.cacheDir.resolve("image_cache"))
                .maxSizeBytes(50 * 1024 * 1024) // 50MB
                .build()
        }
        .componentRegistry {
            add(SvgDecoder(context))
        }
        .build()
}

// Background task optimization
class SyncWorker(
    context: Context,
    workerParams: WorkerParameters,
    private val syncService: CloudSyncService,
    private val guestRepository: GuestRepository
) : CoroutineWorker(context, workerParams) {
    
    override suspend fun doWork(): Result {
        return try {
            // Perform guest data retention cleanup
            guestRepository.performRetentionCleanup()
            
            // Sync user data if logged in
            if (AuthHelper.isUserLoggedIn(applicationContext)) {
                syncService.performBackgroundSync()
            }
            
            Result.success()
        } catch (e: Exception) {
            if (runAttemptCount < 3) {
                Result.retry()
            } else {
                Result.failure()
            }
        }
    }
}
```

This comprehensive Android technical design provides the foundation for building a high-performance, accessible, and user-friendly native Android application that fully implements the mLog vision with a guest-first approach, deep Google ecosystem integration, and Material Design excellence.