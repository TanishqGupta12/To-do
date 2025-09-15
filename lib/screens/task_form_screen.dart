import 'dart:async';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'package:todo_app/models.dart';
import 'package:todo_app/services/document_parser_service.dart';

class TaskFormScreen extends StatefulWidget {
  final Task? task;
  final int? index;
  final Function(Task) onSave;
  final bool isDarkMode;

  const TaskFormScreen({super.key, this.task, this.index, required this.onSave, this.isDarkMode = false});

  @override
  State<TaskFormScreen> createState() => _TaskFormScreenState();
}

class _TaskFormScreenState extends State<TaskFormScreen> {
  final _formKey = GlobalKey<FormState>();

  final titleController = TextEditingController();
  final descController = TextEditingController();
  
  // Performance optimization: Debounce timer for text changes
  Timer? _debounceTimer;

  Category? selectedCategory;
  Priority selectedPriority = Priority.medium;
  DateTime? selectedDate;

  // Predefined categories
  late final List<Category> categories;

  List<Subtask> subtasks = [];
  List<Attachment> attachments = [];
  String? recurring;
  List<String> selectedDays = [];
  bool enableNotification = false;
  DateTime? notificationTime;
  bool use24HourFormat = true; // Default to 24-hour format
  String? importedDocumentContent;
  String? importedDocumentName;

  @override
  void initState() {
    super.initState();
    
    // Debug: Ensure features are loaded
    print('TaskFormScreen: Initializing with all features');
    
    // Feature flags to ensure all features are enabled
    const bool enableDocumentImport = true;
    const bool enableNotifications = true;
    const bool enableAttachments = true;
    
    print('Feature flags: DocumentImport=$enableDocumentImport, Notifications=$enableNotifications, Attachments=$enableAttachments');
    
    // Initialize categories
    categories = [
      Category('Work'),
      Category('Personal'),
      Category('Study'),
      Category('Health'),
      Category('Shopping'),
      Category('Other'),
    ];
    
    if (widget.task != null) {
      final t = widget.task!;
      titleController.text = t.title;
      descController.text = t.description;
      
      // Find matching category from predefined list
      selectedCategory = categories.firstWhere(
        (cat) => cat.name == t.category.name,
        orElse: () => t.category, // fallback to original if not found
      );
      
      selectedPriority = t.priority;
      selectedDate = t.dueDate;
      subtasks = List.from(t.subtasks);
      attachments = List.from(t.attachments);
      recurring = t.recurring;
      selectedDays = List.from(t.selectedDays ?? []);
      enableNotification = t.enableNotification ?? false;
      notificationTime = t.notificationTime;
    }
  }

  @override
  void dispose() {
    // Clean up resources for better memory management
    titleController.dispose();
    descController.dispose();
    _debounceTimer?.cancel();
    super.dispose();
  }

  Future<void> pickFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        allowMultiple: false,
        type: FileType.custom,
        allowedExtensions: ['txt'],
      );

      if (result != null && result.files.isNotEmpty) {
        final file = File(result.files.first.path!);
        
        // Directly extract tasks from the file
        await parseDocumentForTasks(file);
      }
    } catch (e) {
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error selecting file: $e'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> pickAttachment() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        allowMultiple: true,
        type: FileType.custom,
        allowedExtensions: [
          // Images
          'jpg', 'jpeg', 'png', 'gif', 'bmp', 'webp',
          // Videos
          'mp4', 'avi', 'mov', 'wmv', 'flv', 'webm', 'mkv',
          // Music/Audio
          'mp3', 'wav', 'flac', 'aac', 'ogg', 'm4a',
          // Documents
          'pdf', 'txt', 'csv'
        ],
      );

      if (result != null && result.files.isNotEmpty) {
        int addedCount = 0;
        for (final file in result.files) {
          if (file.path != null) {
            // Double-check file extension
            final fileName = file.name.toLowerCase();
            final allowedExtensions = [
              'jpg', 'jpeg', 'png', 'gif', 'bmp', 'webp',
              'mp4', 'avi', 'mov', 'wmv', 'flv', 'webm', 'mkv',
              'mp3', 'wav', 'flac', 'aac', 'ogg', 'm4a',
              'pdf', 'txt', 'csv'
            ];
            
            final hasValidExtension = allowedExtensions.any((ext) => 
                fileName.endsWith('.$ext'));
            
            if (hasValidExtension) {
              final attachment = Attachment(file.path!, file.name);
              setState(() {
                attachments.add(attachment);
              });
              addedCount++;
            }
          }
        }
        
        if (addedCount > 0) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Added $addedCount attachment(s)'),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 2),
            ),
          );
        } else {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
              content: Text('No valid files selected. Allowed types: Images, Videos, Music, PDF, TXT, CSV'),
              backgroundColor: Colors.orange,
              duration: Duration(seconds: 3),
            ),
          );
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error selecting files: $e'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }



  Future<void> parseDocumentForTasks(File file) async {
    try {
      // Store document content for viewing
      importedDocumentContent = await file.readAsString();
      importedDocumentName = file.path.split('/').last;
      
      final result = await DocumentParserService().parseDocument(file);
      
      if (result.success && result.tasks.isNotEmpty) {
        // Show dialog to select which tasks to import
        await _showTaskImportDialog(result.tasks);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result.error ?? 'No tasks found in document'),
            backgroundColor: Colors.orange,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error parsing document: $e'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  void _showFormatInfo() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Row(
            children: [
              Icon(Icons.info_outline, color: Colors.purple),
              const SizedBox(width: 8),
              const Text('Import Format Guide'),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Supported Format:',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey[300]!),
                  ),
                  child: const Text(
                    '• File Type: .txt (plain text)\n'
                    '• Encoding: UTF-8\n'
                    '• Case Sensitive: Yes',
                    style: TextStyle(fontFamily: 'monospace'),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Required Format:',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.blue[50],
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.blue[200]!),
                  ),
                  child: Text(
                    'Task:Day 1 – Push Strength + Core\n'
                    'sub-task:Warm-up: 5 min treadmill\n'
                    'sub-task:Bench Press – 4×8–10\n'
                    'sub-task:Overhead Press – 3×10–12\n\n'
                    'Task:Day 2 – Pull Strength\n'
                    'sub-task:Deadlift – 4×6–8\n'
                    'sub-task:Pull-Ups – 4×8–10',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                      color: Colors.blue[800],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Important Rules:',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 8),
                const Text(
                  '• Main tasks must start with "Task:"\n'
                  '• Subtasks must start with "sub-task:"\n'
                  '• No extra spaces before prefixes\n'
                  '• Each task/subtask on new line\n'
                  '• Empty lines are ignored',
                  style: TextStyle(fontSize: 14),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.orange[100],
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.orange[300]!),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.warning, color: Colors.orange[700], size: 20),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Save your file as .txt format before importing!',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Got it!'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showTaskImportDialog(List<ParsedTask> parsedTasks) async {
    final selectedTasks = <ParsedTask>[];
    
    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Create Tasks from Document'),
          content: SizedBox(
            width: double.maxFinite,
            height: 400,
            child: ListView.builder(
              itemCount: parsedTasks.length,
              itemBuilder: (context, index) {
                final task = parsedTasks[index];
                final isSelected = selectedTasks.contains(task);
                
                return Card(
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  child: CheckboxListTile(
                    title: Text(
                      task.title,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (task.description.isNotEmpty)
                          Text(task.description, style: const TextStyle(fontSize: 12)),
                        if (task.subtasks.isNotEmpty)
                          Text(
                            '${task.subtasks.length} subtasks',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey[600],
                            ),
                          ),
                      ],
                    ),
                    value: isSelected,
                    onChanged: (value) {
                      setState(() {
                        if (value == true) {
                          selectedTasks.add(task);
                        } else {
                          selectedTasks.remove(task);
                        }
                      });
                    },
                  ),
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: selectedTasks.isEmpty ? null : () {
                _importSelectedTasks(selectedTasks);
                Navigator.pop(context);
              },
              child: Text('Create ${selectedTasks.length} Task(s)'),
            ),
          ],
        ),
      ),
    );
  }

  void _importSelectedTasks(List<ParsedTask> selectedTasks) async {
    if (selectedTasks.isEmpty) return;
    
    try {
      final tasksBox = Hive.box<Task>('tasks');
      int createdCount = 0;
      
      for (final parsedTask in selectedTasks) {
        // Create a new task from parsed data
        final newTask = Task(
          title: parsedTask.title,
          description: parsedTask.description,
          category: selectedCategory ?? categories.first, // Use current category or default
          priority: selectedPriority,
          status: Status.todo,
          dueDate: selectedDate,
          subtasks: parsedTask.subtasks,
          attachments: attachments,
          recurring: recurring,
          selectedDays: selectedDays.isEmpty ? null : selectedDays,
          enableNotification: enableNotification,
          notificationTime: notificationTime,
          enableAlarm: enableNotification,
          alarmHours: enableNotification ? 9 : null,
          alarmMinutes: enableNotification ? 0 : null,
          taskStartTime: enableNotification ? DateTime.now() : null,
        );
        
        // Add to database
        await tasksBox.add(newTask);
        createdCount++;
      }
      
      // Show success message
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Successfully created $createdCount task(s) from document!'),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 3),
        ),
      );
      
      // Navigate back to home screen to see the new tasks
      Navigator.pop(context);
      
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error creating tasks: $e'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  void _updateTaskStatusBasedOnSubtasks() {
    if (subtasks.isEmpty) return;
    
    final completedSubtasks = subtasks.where((s) => s.isCompleted).length;
    final totalSubtasks = subtasks.length;
    
    // Update task status based on subtask completion
    // This will be handled when the task is saved
  }

  void _editSubtask(int index) async {
    final controller = TextEditingController(text: subtasks[index].title);
    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: widget.isDarkMode ? const Color(0xFF1E293B) : Colors.white,
        title: Text(
          "Edit Subtask",
          style: TextStyle(
            color: widget.isDarkMode ? Colors.white : Colors.black87,
          ),
        ),
        content: TextField(
          controller: controller,
          style: TextStyle(
            color: widget.isDarkMode ? Colors.black87 : Colors.black87,
          ),
          decoration: InputDecoration(
            hintText: "Enter subtask title",
            hintStyle: TextStyle(
              color: widget.isDarkMode ? Colors.black54 : Colors.black54,
            ),
            filled: true,
            fillColor: widget.isDarkMode ? Colors.white : Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(
                color: widget.isDarkMode ? Colors.white.withOpacity(0.3) : Colors.grey[300]!,
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(
                color: widget.isDarkMode ? Colors.white.withOpacity(0.3) : Colors.grey[300]!,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(
                color: widget.isDarkMode ? Colors.blue[300]! : Colors.blue,
                width: 2,
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: widget.isDarkMode ? Colors.white70 : Colors.black54,
            ),
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: widget.isDarkMode ? Colors.blue[300] : Colors.blue,
            ),
            onPressed: () {
              setState(() {
                subtasks[index].title = controller.text.trim();
              });
              Navigator.pop(context);
            },
            child: const Text("Save"),
          ),
        ],
      ),
    );
  }

  void _deleteSubtask(int index) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Delete Subtask"),
        content: const Text("Are you sure you want to delete this subtask?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () {
              setState(() {
                subtasks.removeAt(index);
                _updateTaskStatusBasedOnSubtasks();
              });
              Navigator.pop(context);
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text("Delete"),
          ),
        ],
      ),
    );
  }

  void _saveTask() {
    if (_formKey.currentState!.validate()) {
      if (selectedCategory == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Please select category")),
        );
        return;
      }

      // Validate recurring and select days
      if (recurring != null && recurring!.isNotEmpty && selectedDays.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Please select at least one day for recurring notifications"),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      final task = Task(
        title: titleController.text.trim(),
        description: descController.text.trim(),
        category: selectedCategory!,
        priority: selectedPriority,
        status: widget.task?.status ?? Status.todo, // Preserve existing status for edits, default to todo for new tasks
        dueDate: selectedDate,
        subtasks: subtasks,
        attachments: attachments,
        recurring: recurring,
        selectedDays: selectedDays.isEmpty ? null : selectedDays,
        enableNotification: enableNotification,
        notificationTime: notificationTime,
        enableAlarm: enableNotification,
        alarmHours: enableNotification ? 9 : null,
        alarmMinutes: enableNotification ? 0 : null,
        taskStartTime: enableNotification ? DateTime.now() : null,
      );

      widget.onSave(task);
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Debug: Ensure all features are being built
    print('TaskFormScreen: Building with all features enabled');
    
    return Scaffold(
      backgroundColor: widget.isDarkMode ? const Color(0xFF0A0E1A) : Colors.grey[50],
      appBar: AppBar(
        title: Text(
          widget.task != null ? "Edit Task" : "Create New Task",
          style: TextStyle(
            color: widget.isDarkMode ? Colors.white : Colors.black87,
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: widget.isDarkMode ? const Color(0xFF1A1F2E) : Theme.of(context).colorScheme.inversePrimary,
        elevation: widget.isDarkMode ? 8 : 0,
        shadowColor: widget.isDarkMode ? Colors.black.withOpacity(0.3) : Colors.transparent,
        actions: [
          IconButton(
            onPressed: pickFile,
            icon: const Icon(Icons.upload_file),
            tooltip: 'Import Document (.txt)',
            style: IconButton.styleFrom(
              backgroundColor: Colors.purple[100],
              foregroundColor: Colors.purple[800],
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            onPressed: pickAttachment,
            icon: const Icon(Icons.attach_file),
            tooltip: 'Add Attachments (Images, Videos, Music, PDF, TXT, CSV)',
            style: IconButton.styleFrom(
              backgroundColor: Colors.blue[100],
              foregroundColor: Colors.blue[800],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton.icon(
            onPressed: _saveTask,
            icon: const Icon(Icons.save),
            label: const Text('Save'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.primary,
              foregroundColor: Colors.white,
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: ListView(
            physics: const BouncingScrollPhysics(),
            children: [
              TextFormField(
                controller: titleController,
                style: TextStyle(
                  color: widget.isDarkMode ? Colors.white : Colors.black87,
                ),
                decoration: InputDecoration(
                  labelText: 'Title',
                  labelStyle: TextStyle(
                    color: widget.isDarkMode ? Colors.white70 : Colors.black54,
                  ),
                  filled: true,
                  fillColor: widget.isDarkMode ? const Color(0xFF1E293B) : Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(
                      color: widget.isDarkMode ? Colors.white.withOpacity(0.2) : Colors.grey[300]!,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(
                      color: widget.isDarkMode ? Colors.white.withOpacity(0.2) : Colors.grey[300]!,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(
                      color: widget.isDarkMode ? Colors.blue[300]! : Colors.blue,
                      width: 2,
                    ),
                  ),
                ),
                validator: (val) =>
                    val == null || val.isEmpty ? "Title required" : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: descController,
                style: TextStyle(
                  color: widget.isDarkMode ? Colors.white : Colors.black87,
                ),
                decoration: InputDecoration(
                  labelText: 'Description',
                  labelStyle: TextStyle(
                    color: widget.isDarkMode ? Colors.white70 : Colors.black54,
                  ),
                  filled: true,
                  fillColor: widget.isDarkMode ? const Color(0xFF1E293B) : Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(
                      color: widget.isDarkMode ? Colors.white.withOpacity(0.2) : Colors.grey[300]!,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(
                      color: widget.isDarkMode ? Colors.white.withOpacity(0.2) : Colors.grey[300]!,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(
                      color: widget.isDarkMode ? Colors.blue[300]! : Colors.blue,
                      width: 2,
                    ),
                  ),
                ),
                maxLines: 3,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<Category>(
                value: selectedCategory,
                style: TextStyle(
                  color: widget.isDarkMode ? Colors.white : Colors.black87,
                ),
                dropdownColor: widget.isDarkMode ? const Color(0xFF1E293B) : Colors.white,
                decoration: InputDecoration(
                  labelText: 'Category',
                  labelStyle: TextStyle(
                    color: widget.isDarkMode ? Colors.white70 : Colors.black54,
                  ),
                  filled: true,
                  fillColor: widget.isDarkMode ? const Color(0xFF1E293B) : Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(
                      color: widget.isDarkMode ? Colors.white.withOpacity(0.2) : Colors.grey[300]!,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(
                      color: widget.isDarkMode ? Colors.white.withOpacity(0.2) : Colors.grey[300]!,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(
                      color: widget.isDarkMode ? Colors.blue[300]! : Colors.blue,
                      width: 2,
                    ),
                  ),
                ),
                hint: Text(
                  'Select Category',
                  style: TextStyle(
                    color: widget.isDarkMode ? Colors.white54 : Colors.black54,
                  ),
                ),
                items: categories
                    .map((c) => DropdownMenuItem(
                          value: c,
                          child: Text(
                            c.name,
                            style: TextStyle(
                              color: widget.isDarkMode ? Colors.white : Colors.black87,
                            ),
                          ),
                        ))
                    .toList(),
                onChanged: (val) => setState(() => selectedCategory = val!),
                validator: (val) => val == null ? "Category required" : null,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<Priority>(
                value: selectedPriority,
                style: TextStyle(
                  color: widget.isDarkMode ? Colors.white : Colors.black87,
                ),
                dropdownColor: widget.isDarkMode ? const Color(0xFF1E293B) : Colors.white,
                decoration: InputDecoration(
                  labelText: 'Priority',
                  labelStyle: TextStyle(
                    color: widget.isDarkMode ? Colors.white70 : Colors.black54,
                  ),
                  filled: true,
                  fillColor: widget.isDarkMode ? const Color(0xFF1E293B) : Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(
                      color: widget.isDarkMode ? Colors.white.withOpacity(0.2) : Colors.grey[300]!,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(
                      color: widget.isDarkMode ? Colors.white.withOpacity(0.2) : Colors.grey[300]!,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(
                      color: widget.isDarkMode ? Colors.blue[300]! : Colors.blue,
                      width: 2,
                    ),
                  ),
                ),
                items: Priority.values
                    .map((p) => DropdownMenuItem(
                          value: p,
                          child: Text(
                            p.name.toUpperCase(),
                            style: TextStyle(
                              color: widget.isDarkMode ? Colors.white : Colors.black87,
                            ),
                          ),
                        ))
                    .toList(),
                onChanged: (val) => setState(() => selectedPriority = val!),
              ),
              const SizedBox(height: 16),
              
              
              // Notification Settings
              Card(
                color: widget.isDarkMode ? const Color(0xFF1E293B) : Colors.white,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.notifications, color: Colors.orange),
                          const SizedBox(width: 8),
                          Text(
                            "Notification Settings",
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              color: widget.isDarkMode ? Colors.white : Colors.black87,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SwitchListTile(
                        title: Text(
                          "Enable Notifications",
                          style: TextStyle(
                            color: widget.isDarkMode ? Colors.white : Colors.black87,
                          ),
                        ),
                        subtitle: Text(
                          "Get reminders for this task",
                          style: TextStyle(
                            color: widget.isDarkMode ? Colors.white70 : Colors.black54,
                          ),
                        ),
                        value: enableNotification,
                        onChanged: (value) {
                          setState(() {
                            enableNotification = value;
                            if (!value) {
                              notificationTime = null;
                            }
                            // Don't set default time - user must choose their own time
                          });
                        },
                        activeColor: Theme.of(context).colorScheme.primary,
                      ),
                      if (enableNotification) ...[
                        const SizedBox(height: 8),
              ListTile(
                          title: Text(
                            "Notification Time",
                            style: TextStyle(
                              color: widget.isDarkMode ? Colors.white : Colors.black87,
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                notificationTime != null
                                    ? _formatTime(notificationTime!)
                                    : "Please set your notification time",
                                style: TextStyle(
                                  color: widget.isDarkMode ? Colors.white70 : Colors.black54,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Icon(
                                    use24HourFormat ? Icons.schedule_rounded : Icons.access_time_rounded,
                                    size: 16,
                                    color: widget.isDarkMode 
                                        ? (use24HourFormat ? Colors.blue[300] : Colors.orange[300])
                                        : (use24HourFormat ? Colors.blue[600] : Colors.orange[600]),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    use24HourFormat ? '24-hour format' : '12-hour format (AM/PM)',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: widget.isDarkMode 
                                          ? (use24HourFormat ? Colors.blue[300] : Colors.orange[300])
                                          : (use24HourFormat ? Colors.blue[600] : Colors.orange[600]),
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Time format toggle
                              Container(
                                decoration: BoxDecoration(
                                  color: use24HourFormat ? Colors.blue[50] : Colors.orange[50],
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: use24HourFormat ? Colors.blue[300]! : Colors.orange[300]!,
                                    width: 1.5,
                                  ),
                                ),
                                child: IconButton(
                                  icon: Icon(
                                    use24HourFormat ? Icons.schedule_rounded : Icons.access_time_rounded,
                                    color: use24HourFormat ? Colors.blue[700] : Colors.orange[700],
                                    size: 20,
                                  ),
                                  tooltip: use24HourFormat ? 'Switch to 12-hour format (AM/PM)' : 'Switch to 24-hour format',
                                  onPressed: () {
                                    setState(() {
                                      use24HourFormat = !use24HourFormat;
                                    });
                                  },
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                decoration: BoxDecoration(
                                  color: Colors.grey[100],
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: Colors.grey[300]!,
                                    width: 1,
                                  ),
                                ),
                                child: IconButton(
                                  icon: const Icon(
                                    Icons.access_time_rounded,
                                    color: Colors.grey,
                                    size: 20,
                                  ),
                                  tooltip: 'Set notification time',
                                  onPressed: () async {
                                    final time = await showTimePicker(
                    context: context,
                                      initialTime: notificationTime != null
                                          ? TimeOfDay.fromDateTime(notificationTime!)
                                          : TimeOfDay.now(),
                                      builder: (context, child) {
                                        return MediaQuery(
                                          data: MediaQuery.of(context).copyWith(
                                            alwaysUse24HourFormat: use24HourFormat,
                                          ),
                                          child: child!,
                                        );
                                      },
                                    );
                                    if (time != null) {
                                      setState(() {
                                        final now = DateTime.now();
                                        notificationTime = DateTime(
                                          now.year,
                                          now.month,
                                          now.day,
                                          time.hour,
                                          time.minute,
                                        );
                                      });
                                    }
                                  },
                                ),
                              ),
                            ],
                          ),
              ),
              const SizedBox(height: 16),
                        
                        // Recurring Field
              DropdownButtonFormField<String>(
                value: recurring ?? '',
                style: TextStyle(
                  color: widget.isDarkMode ? Colors.white : Colors.black87,
                ),
                dropdownColor: widget.isDarkMode ? const Color(0xFF1E293B) : Colors.white,
                decoration: InputDecoration(
                  labelText: 'Recurring',
                  labelStyle: TextStyle(
                    color: widget.isDarkMode ? Colors.white70 : Colors.black54,
                  ),
                  filled: true,
                  fillColor: widget.isDarkMode ? const Color(0xFF1E293B) : Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(
                      color: widget.isDarkMode ? Colors.white.withOpacity(0.2) : Colors.grey[300]!,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(
                      color: widget.isDarkMode ? Colors.white.withOpacity(0.2) : Colors.grey[300]!,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(
                      color: widget.isDarkMode ? Colors.blue[300]! : Colors.blue,
                      width: 2,
                    ),
                  ),
                ),
                hint: Text(
                  'Select recurring option',
                  style: TextStyle(
                    color: widget.isDarkMode ? Colors.white54 : Colors.black54,
                  ),
                ),
                items: [
                  DropdownMenuItem(
                    value: '', 
                    child: Text(
                      'None',
                      style: TextStyle(
                        color: widget.isDarkMode ? Colors.white : Colors.black87,
                      ),
                    ),
                  ),
                  DropdownMenuItem(
                    value: 'daily', 
                    child: Text(
                      'Daily',
                      style: TextStyle(
                        color: widget.isDarkMode ? Colors.white : Colors.black87,
                      ),
                    ),
                  ),
                  DropdownMenuItem(
                    value: 'weekly', 
                    child: Text(
                      'Weekly',
                      style: TextStyle(
                        color: widget.isDarkMode ? Colors.white : Colors.black87,
                      ),
                    ),
                  ),
                  DropdownMenuItem(
                    value: 'monthly', 
                    child: Text(
                      'Monthly',
                      style: TextStyle(
                        color: widget.isDarkMode ? Colors.white : Colors.black87,
                      ),
                    ),
                  ),
                ],
                          onChanged: (val) {
                            setState(() {
                              recurring = val == '' ? null : val;
                              // Clear selected days when recurring changes
                              if (recurring == null) {
                                selectedDays.clear();
                              }
                            });
                          },
                        ),
                        
                        // Select Days Field - only show when recurring is selected
                        if (recurring != null && recurring!.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          Text(
                            "Select Days *", 
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              color: Colors.red[700],
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              'Sunday', 'Monday', 'Tuesday', 'Wednesday', 
                              'Thursday', 'Friday', 'Saturday'
                            ].map((day) {
                              final isSelected = selectedDays.contains(day.toLowerCase());
                              return FilterChip(
                                label: Text(day),
                                selected: isSelected,
                                onSelected: (selected) {
                                  setState(() {
                                    if (selected) {
                                      selectedDays.add(day.toLowerCase());
                                    } else {
                                      selectedDays.remove(day.toLowerCase());
                                    }
                                  });
                                },
                                selectedColor: Theme.of(context).colorScheme.primary.withOpacity(0.2),
                                checkmarkColor: Theme.of(context).colorScheme.primary,
                                side: BorderSide(
                                  color: isSelected 
                                      ? Theme.of(context).colorScheme.primary 
                                      : Colors.grey[300]!,
                                ),
                              );
                            }).toList(),
                          ),
                          if (selectedDays.isEmpty)
                            Container(
                              margin: const EdgeInsets.only(top: 8),
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.red[50],
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.red[200]!),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.warning, color: Colors.red[700], size: 16),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Please select at least one day for recurring notifications',
                                    style: TextStyle(
                                      color: Colors.red[700],
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                        
                        const SizedBox(height: 16),
                        // Custom Date Field under notifications
              ListTile(
                          title: Text(
                            "Custom Date (Optional)",
                            style: TextStyle(
                              color: widget.isDarkMode ? Colors.white : Colors.black87,
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          subtitle: Text(
                            selectedDate == null 
                                ? "Set a custom date for notifications" 
                                : "Date: ${selectedDate!.toLocal().toString().split(' ')[0]}",
                            style: TextStyle(
                              color: widget.isDarkMode ? Colors.white70 : Colors.black54,
                              fontSize: 14,
                            ),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (selectedDate != null)
                                IconButton(
                                  icon: const Icon(Icons.clear, color: Colors.red),
                                  onPressed: () {
                                    setState(() => selectedDate = null);
                                  },
                                ),
                              Icon(
                                Icons.calendar_today,
                                color: widget.isDarkMode ? Colors.white70 : Colors.black54,
                              ),
                            ],
                          ),
                onTap: () async {
                  final date = await showDatePicker(
                    context: context,
                    initialDate: selectedDate ?? DateTime.now(),
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                  );
                  if (date != null) {
                    setState(() => selectedDate = date);
                  }
                },
              ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: widget.isDarkMode 
                                ? Colors.blue[900]?.withOpacity(0.3)
                                : Colors.blue[50],
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: widget.isDarkMode 
                                  ? Colors.blue[300]!
                                  : Colors.blue[200]!,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.info, 
                                    color: widget.isDarkMode 
                                        ? Colors.blue[300]
                                        : Colors.blue[700], 
                                    size: 16,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    "Notification Schedule:",
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: widget.isDarkMode 
                                          ? Colors.blue[300]
                                          : Colors.blue[700],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              // Show notification schedule based on current settings
                              Text(
                                _getNotificationScheduleText(),
                                style: TextStyle(
                                  color: widget.isDarkMode 
                                      ? Colors.white70
                                      : Colors.black87,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                "Subtasks", 
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: widget.isDarkMode ? Colors.white : Colors.black87,
                  fontWeight: FontWeight.bold,
                ),
              ),
              ...subtasks.asMap().entries.map((entry) {
                final index = entry.key;
                final s = entry.value;
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: widget.isDarkMode 
                        ? const Color(0xFF1E293B)
                        : Colors.white,
                    border: Border.all(
                      color: widget.isDarkMode 
                          ? Colors.white.withOpacity(0.2)
                          : Colors.grey[300]!,
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: CheckboxListTile(
                    title: Text(
                      s.title,
                      style: TextStyle(
                        color: widget.isDarkMode ? Colors.white : Colors.black87,
                      ),
                    ),
                    value: s.isCompleted,
                    onChanged: (val) {
                      setState(() {
                        s.isCompleted = val!;
                        // Auto-update main task status based on subtask completion
                        _updateTaskStatusBasedOnSubtasks();
                      });
                    },
                    secondary: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: Icon(
                            Icons.edit, 
                            size: 20,
                            color: widget.isDarkMode ? Colors.white70 : Colors.black54,
                          ),
                          onPressed: () => _editSubtask(index),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete, size: 20, color: Colors.red),
                          onPressed: () => _deleteSubtask(index),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: widget.isDarkMode ? Colors.white70 : Colors.black54,
                ),
                onPressed: () async {
                  final controller = TextEditingController();
                  await showDialog(
                    context: context,
                    builder: (_) => AlertDialog(
                      backgroundColor: widget.isDarkMode ? const Color(0xFF1E293B) : Colors.white,
                      title: Text(
                        "New Subtask",
                        style: TextStyle(
                          color: widget.isDarkMode ? Colors.white : Colors.black87,
                        ),
                      ),
                      content: TextField(
                        controller: controller,
                        style: TextStyle(
                          color: widget.isDarkMode ? Colors.black87 : Colors.black87,
                        ),
                        decoration: InputDecoration(
                          hintText: "Enter subtask title",
                          hintStyle: TextStyle(
                            color: widget.isDarkMode ? Colors.black54 : Colors.black54,
                          ),
                          filled: true,
                          fillColor: widget.isDarkMode ? Colors.white : Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(
                              color: widget.isDarkMode ? Colors.white.withOpacity(0.3) : Colors.grey[300]!,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(
                              color: widget.isDarkMode ? Colors.white.withOpacity(0.3) : Colors.grey[300]!,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(
                              color: widget.isDarkMode ? Colors.blue[300]! : Colors.blue,
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                      actions: [
                        TextButton(
                          style: TextButton.styleFrom(
                            foregroundColor: widget.isDarkMode ? Colors.white70 : Colors.black54,
                          ),
                          onPressed: () => Navigator.pop(context),
                          child: const Text("Cancel"),
                        ),
                        TextButton(
                          style: TextButton.styleFrom(
                            foregroundColor: widget.isDarkMode ? Colors.blue[300] : Colors.blue,
                          ),
                          onPressed: () {
                            setState(() {
                              subtasks.add(Subtask(controller.text));
                            });
                            Navigator.pop(context);
                          },
                          child: const Text("Add"),
                        )
                      ],
                    ),
                  );
                },
                icon: const Icon(Icons.add),
                label: const Text("Add Subtask"),
              ),
              
              // Bottom Sections: Document Import, and Attachments
              const SizedBox(height: 24),
              
              
              // Document Import Section
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: widget.isDarkMode 
                      ? const Color(0xFF1E293B)
                      : Colors.purple[50],
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: widget.isDarkMode 
                        ? Colors.white.withOpacity(0.2)
                        : Colors.purple[200]!, 
                    width: 2,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.purple,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(Icons.upload_file, color: Colors.white, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "Import Document",
                                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: widget.isDarkMode 
                                      ? Colors.white
                                      : Colors.purple[800],
                                ),
                              ),
                              Text(
                                "Upload workout plan or task list",
                                style: TextStyle(
                                  color: widget.isDarkMode 
                                      ? Colors.white70
                                      : Colors.grey, 
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: _showFormatInfo,
                          icon: Icon(
                            Icons.info_outline, 
                            color: widget.isDarkMode 
                                ? Colors.purple[300]
                                : Colors.purple,
                          ),
                          tooltip: 'Format Information',
                          style: IconButton.styleFrom(
                            backgroundColor: widget.isDarkMode 
                                ? Colors.purple.withOpacity(0.2)
                                : Colors.purple[100],
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                onPressed: pickFile,
                        icon: const Icon(Icons.file_upload),
                        label: const Text('Choose File to Import'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.purple,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              
              const SizedBox(height: 16),
              
              // Attachments Section
              Card(
                color: widget.isDarkMode ? const Color(0xFF1E293B) : Colors.white,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.attach_file, 
                            color: widget.isDarkMode ? Colors.blue[300] : Colors.blue,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            "Attachments",
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              color: widget.isDarkMode ? Colors.white : Colors.black87,
                            ),
                          ),
                          const Spacer(),
                          ElevatedButton.icon(
                            onPressed: pickAttachment,
                            icon: const Icon(Icons.add, size: 16),
                            label: const Text('Add Files'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: widget.isDarkMode 
                                  ? Colors.blue.withOpacity(0.2)
                                  : Colors.blue[100],
                              foregroundColor: widget.isDarkMode 
                                  ? Colors.blue[300]
                                  : Colors.blue[800],
                              elevation: 0,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (attachments.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: widget.isDarkMode 
                                ? Colors.grey[800]?.withOpacity(0.3)
                                : Colors.grey[50],
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: widget.isDarkMode 
                                  ? Colors.white.withOpacity(0.1)
                                  : Colors.grey[300]!,
                            ),
                          ),
                          child: Center(
                            child: Text(
                              'No attachments added yet',
                              style: TextStyle(
                                color: widget.isDarkMode 
                                    ? Colors.white70
                                    : Colors.grey,
                              ),
                            ),
                          ),
                        )
                      else
                        ...attachments.asMap().entries.map((entry) {
                          final index = entry.key;
                          final attachment = entry.value;
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.blue[50],
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.blue[200]!),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  _getFileIcon(attachment.fileName),
                                  color: Colors.blue[600],
                                  size: 20,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        attachment.fileName,
                                        style: const TextStyle(fontWeight: FontWeight.w500),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        attachment.filePath,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey[600],
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                      onPressed: () {
                        setState(() {
                                      attachments.removeAt(index);
                        });
                      },
                                  icon: const Icon(Icons.delete, color: Colors.red),
                                  tooltip: 'Remove attachment',
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showImportedDocument() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              Icon(Icons.description, color: Colors.green[600]),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Document: $importedDocumentName',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: double.maxFinite,
            height: 400,
            child: SingleChildScrollView(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey[300]!),
                ),
                child: SelectableText(
                  importedDocumentContent ?? 'No content available',
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  IconData _getFileIcon(String fileName) {
    final extension = fileName.toLowerCase().split('.').last;
    switch (extension) {
      case 'pdf':
        return Icons.picture_as_pdf;
      case 'doc':
      case 'docx':
        return Icons.description;
      case 'txt':
        return Icons.text_snippet;
      case 'jpg':
      case 'jpeg':
      case 'png':
      case 'gif':
        return Icons.image;
      case 'mp4':
      case 'avi':
      case 'mov':
        return Icons.video_file;
      case 'mp3':
      case 'wav':
        return Icons.audio_file;
      default:
        return Icons.insert_drive_file;
    }
  }

  String _formatTime(DateTime time) {
    if (use24HourFormat) {
      return "${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}";
    } else {
      final hour = time.hour == 0 ? 12 : (time.hour > 12 ? time.hour - 12 : time.hour);
      final period = time.hour < 12 ? 'AM' : 'PM';
      return "${hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')} $period";
    }
  }

  String _getNotificationScheduleText() {
    // Case 1: Custom notification time only
    if (notificationTime != null && 
        (recurring == null || recurring!.isEmpty) && 
        selectedDays.isEmpty && 
        selectedDate == null) {
      return "• Custom time: ${_formatTime(notificationTime!)}";
    }
    // Case 2: Custom date only
    else if (selectedDate != null && 
             (recurring == null || recurring!.isEmpty) && 
             selectedDays.isEmpty) {
      return "• 1 hour before custom date (${selectedDate!.day}/${selectedDate!.month}/${selectedDate!.year})";
    }
    // Case 3: Recurring + selected days
    else if (recurring != null && recurring!.isNotEmpty && selectedDays.isNotEmpty) {
      if (notificationTime != null) {
        return "• ${recurring!.toUpperCase()} on ${selectedDays.map((d) => d.substring(0, 3).toUpperCase()).join(", ")} at ${_formatTime(notificationTime!)}";
      } else {
        return "• ${recurring!.toUpperCase()} on ${selectedDays.map((d) => d.substring(0, 3).toUpperCase()).join(", ")} at 09:00 (default)";
      }
    }
    // Case 4: Selected days only
    else if (selectedDays.isNotEmpty) {
      if (notificationTime != null) {
        return "• Weekly on ${selectedDays.map((d) => d.substring(0, 3).toUpperCase()).join(", ")} at ${_formatTime(notificationTime!)}";
      } else {
        return "• Weekly on ${selectedDays.map((d) => d.substring(0, 3).toUpperCase()).join(", ")} at 09:00 (default)";
      }
    }
    // Case 5: Recurring only
    else if (recurring != null && recurring!.isNotEmpty) {
      if (notificationTime != null) {
        return "• ${recurring!.toUpperCase()} at ${_formatTime(notificationTime!)}";
      } else {
        return "• ${recurring!.toUpperCase()} at 09:00 (default)";
      }
    }
    // Default case
    else {
      return "• No schedule set - please add recurring, days, custom time, or custom date";
    }
  }
}