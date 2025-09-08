const express = require('express');
const fs = require('fs');
const path = require('path');
const matter = require('gray-matter');
const { marked } = require('marked');

const app = express();
const PORT = process.env.PORT || 4004;

// Serve static files
app.use(express.static(path.join(__dirname, 'public')));

// Function to read and parse markdown tasks from a folder
function readTasksFromFolder(folderName) {
    const folderPath = path.join(__dirname, folderName);
    
    if (!fs.existsSync(folderPath)) {
        return [];
    }
    
    try {
        const files = fs.readdirSync(folderPath);
        const markdownFiles = files.filter(file => file.endsWith('.md'));
        
        return markdownFiles.map(file => {
            const filePath = path.join(folderPath, file);
            const fileContent = fs.readFileSync(filePath, 'utf8');
            const parsed = matter(fileContent);
            
            return {
                filename: file,
                title: parsed.data.title || file.replace('.md', ''),
                owner: parsed.data.owner || { name: 'Unknown', email: '' },
                assignee: parsed.data.assignee || { name: 'Unassigned', email: '' },
                planned_date: parsed.data.planned_date || '',
                created_date: parsed.data.created_date || '',
                priority: parsed.data.priority || 'medium',
                tags: parsed.data.tags || [],
                content: parsed.content
            };
        });
    } catch (error) {
        console.error(`Error reading tasks from ${folderName}:`, error);
        return [];
    }
}

// API endpoint to get all tasks
app.get('/api/tasks', (req, res) => {
    try {
        // Disable caching
        res.set({
            'Cache-Control': 'no-cache, no-store, must-revalidate',
            'Pragma': 'no-cache',
            'Expires': '0'
        });
        
        const todoTasks = readTasksFromFolder('todo');
        const doingTasks = readTasksFromFolder('doing');
        const onHoldTasks = readTasksFromFolder('on-hold');
        const doneTasks = readTasksFromFolder('done');
        
        res.json({
            todo: todoTasks,
            doing: doingTasks,
            'on-hold': onHoldTasks,
            done: doneTasks
        });
    } catch (error) {
        console.error('Error fetching tasks:', error);
        res.status(500).json({ error: 'Failed to fetch tasks' });
    }
});

// API endpoint to get a specific task with rendered markdown
app.get('/api/task/:folder/:filename', (req, res) => {
    try {
        const { folder, filename } = req.params;
        const folderPath = path.join(__dirname, folder);
        const filePath = path.join(folderPath, filename);
        
        if (!fs.existsSync(filePath)) {
            return res.status(404).json({ error: 'Task not found' });
        }
        
        const fileContent = fs.readFileSync(filePath, 'utf8');
        const parsed = matter(fileContent);
        
        const task = {
            filename: filename,
            folder: folder,
            title: parsed.data.title || filename.replace('.md', ''),
            owner: parsed.data.owner || { name: 'Unknown', email: '' },
            assignee: parsed.data.assignee || { name: 'Unassigned', email: '' },
            planned_date: parsed.data.planned_date || '',
            created_date: parsed.data.created_date || '',
            priority: parsed.data.priority || 'medium',
            tags: parsed.data.tags || [],
            content: parsed.content,
            renderedContent: marked(parsed.content)
        };
        
        res.json(task);
    } catch (error) {
        console.error('Error fetching task detail:', error);
        res.status(500).json({ error: 'Failed to fetch task detail' });
    }
});

// API endpoint to move a task between folders
app.post('/api/task/move', express.json(), (req, res) => {
    try {
        const { filename, fromFolder, toFolder } = req.body;
        
        if (!filename || !fromFolder || !toFolder) {
            return res.status(400).json({ error: 'Missing required parameters' });
        }
        
        const fromPath = path.join(__dirname, fromFolder, filename);
        const toPath = path.join(__dirname, toFolder, filename);
        
        // Check if source file exists
        if (!fs.existsSync(fromPath)) {
            return res.status(404).json({ error: 'Task file not found' });
        }
        
        // Create destination folder if it doesn't exist
        const toFolderPath = path.join(__dirname, toFolder);
        if (!fs.existsSync(toFolderPath)) {
            fs.mkdirSync(toFolderPath, { recursive: true });
        }
        
        // Move the file
        fs.renameSync(fromPath, toPath);
        
        res.json({ success: true, message: 'Task moved successfully' });
    } catch (error) {
        console.error('Error moving task:', error);
        res.status(500).json({ error: 'Failed to move task' });
    }
});

// Serve the main page
app.get('/', (req, res) => {
    res.sendFile(path.join(__dirname, 'public', 'index.html'));
});

app.listen(PORT, () => {
    console.log(`Task Kanban Board running at http://localhost:${PORT}`);
});