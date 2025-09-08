import { useState } from 'react';
import { Button } from '@/components/ui/button';
import { Mic, MicOff } from 'lucide-react';
import { showToast } from '@/utils/toast';

interface VoiceInputProps {
  onEntryParsed: (metricId: string, value: any) => void;
}

// Extend Window interface for Speech Recognition API
declare global {
  interface Window {
    webkitSpeechRecognition: any;
    SpeechRecognition: any;
  }
}

export function VoiceInput({ onEntryParsed: _ }: VoiceInputProps) {
  const [isListening, setIsListening] = useState(false);
  const [transcript, setTranscript] = useState('');
  const [isProcessing, setIsProcessing] = useState(false);

  const startListening = () => {
    const SpeechRecognition = window.SpeechRecognition || window.webkitSpeechRecognition;
    
    if (!SpeechRecognition) {
      showToast('Speech recognition not supported in this browser', 'error');
      return;
    }

    const recognition = new SpeechRecognition();
    recognition.continuous = false;
    recognition.interimResults = true;
    recognition.lang = 'en-US';

    recognition.onstart = () => {
      setIsListening(true);
      setTranscript('');
    };

    recognition.onresult = (event: any) => {
      const result = event.results[event.results.length - 1];
      setTranscript(result[0].transcript);
    };

    recognition.onend = () => {
      setIsListening(false);
      if (transcript.trim()) {
        processVoiceInput(transcript);
      }
    };

    recognition.onerror = (event: any) => {
      setIsListening(false);
      showToast('Speech recognition error', 'error');
      console.error('Speech recognition error:', event);
    };

    recognition.start();
  };

  const processVoiceInput = async (text: string) => {
    setIsProcessing(true);
    
    try {
      // Simple parsing logic - this can be enhanced with AI
      // For now, just demonstrate the concept
      showToast('Voice input received. AI parsing coming soon!', 'info');
      
      // Example: parse "mood 7" or "slept 8 hours"
      const lowerText = text.toLowerCase();
      
      // This is placeholder logic - replace with actual AI parsing
      if (lowerText.includes('mood')) {
        const match = text.match(/\d+/);
        if (match) {
          // Assuming we have a mood metric - this needs proper implementation
          showToast(`Would log mood: ${match[0]}`, 'info');
        }
      }
      
      setTranscript('');
    } catch (error) {
      showToast('Failed to process voice input', 'error');
    } finally {
      setIsProcessing(false);
    }
  };

  return (
    <div className="text-center space-y-4">
      <Button
        size="lg"
        variant={isListening ? 'destructive' : 'default'}
        onClick={isListening ? () => {} : startListening}
        disabled={isProcessing}
        className="w-32 h-32 rounded-full"
      >
        {isListening ? (
          <MicOff className="w-8 h-8" />
        ) : (
          <Mic className="w-8 h-8" />
        )}
      </Button>
      
      <div className="space-y-2">
        <p className="text-sm text-muted-foreground">
          {isListening ? 'Listening...' : 'Tap to speak'}
        </p>
        
        {transcript && (
          <p className="text-sm p-3 bg-muted rounded-lg">
            "{transcript}"
          </p>
        )}
        
        {isProcessing && (
          <p className="text-sm text-muted-foreground">
            Processing...
          </p>
        )}
      </div>
      
      <div className="text-xs text-muted-foreground space-y-1">
        <p>Try saying:</p>
        <p>"I slept 8 hours and feel great"</p>
        <p>"Had coffee at 9am, mood is 7 out of 10"</p>
        <p>"Ran 5 miles in 45 minutes"</p>
      </div>
    </div>
  );
}