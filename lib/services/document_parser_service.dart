import 'dart:io';
import 'dart:convert';
import 'package:todo_app/models.dart';

class DocumentParserService {
  static final DocumentParserService _instance = DocumentParserService._internal();
  factory DocumentParserService() => _instance;
  DocumentParserService._internal();

  /// Parse a text document and extract tasks and subtasks
  Future<DocumentParseResult> parseDocument(File file) async {
    try {
      // Check file extension
      final fileName = file.path.split('/').last.toLowerCase();
      if (!fileName.endsWith('.txt')) {
        return DocumentParseResult(
          success: false,
          error: 'Only TXT files are supported. Please save your document as a plain text (.txt) file.',
          tasks: [],
        );
      }
      
      final content = await file.readAsString(encoding: utf8);
      return _parseContent(content, file.path.split('/').last);
    } catch (e) {
      String errorMessage = 'Error reading file: $e';
      
      // Provide helpful error messages
      if (e.toString().contains('utf-8')) {
        errorMessage = 'File encoding error. Please save your document as a plain text (.txt) file and try again.';
      } else if (e.toString().contains('FileSystemException')) {
        errorMessage = 'Cannot access file. Please make sure the file is not open in another application.';
      }
      
      return DocumentParseResult(
        success: false,
        error: errorMessage,
        tasks: [],
      );
    }
  }

  /// Parse text content and extract tasks and subtasks
  DocumentParseResult _parseContent(String content, String fileName) {
    final lines = content.split('\n');
    final List<ParsedTask> tasks = [];
    ParsedTask? currentTask;
    
    for (int i = 0; i < lines.length; i++) {
      final line = lines[i].trim();
      if (line.isEmpty) continue;

      // Check for main task patterns
      if (_isMainTask(line)) {
        // Save previous task if exists
        if (currentTask != null) {
          tasks.add(currentTask);
        }
        
        // Create new task
        currentTask = ParsedTask(
          title: _extractTaskTitle(line),
          description: '',
          subtasks: [],
          sourceLine: i + 1,
        );
      }
      // Check for subtask patterns
      else if (_isSubtask(line) && currentTask != null) {
        final subtaskTitle = _extractSubtaskTitle(line);
        currentTask.subtasks.add(Subtask(subtaskTitle));
      }
      // Check for description content
      else if (currentTask != null && _isDescription(line)) {
        if (currentTask.description.isEmpty) {
          currentTask.description = line;
        } else {
          currentTask.description += '\n$line';
        }
      }
    }

    // Add the last task
    if (currentTask != null) {
      tasks.add(currentTask);
    }

    return DocumentParseResult(
      success: true,
      tasks: tasks,
      fileName: fileName,
    );
  }

  /// Check if a line represents a main task
  bool _isMainTask(String line) {
    // Only recognize lines that start with "Task:"
    return line.startsWith('Task:');
  }

  /// Check if a line represents a subtask
  bool _isSubtask(String line) {
    // Only recognize lines that start with "sub-task:"
    return line.startsWith('sub-task:');
  }

  /// Check if a line is description content
  bool _isDescription(String line) {
    // For your format, we don't need description content
    return false;
  }

  /// Extract task title from a line
  String _extractTaskTitle(String line) {
    // Remove only the "Task:" prefix, keep everything else including "Day X –"
    return line.replaceFirst(RegExp(r'^Task:'), '').trim();
  }

  /// Extract subtask title from a line
  String _extractSubtaskTitle(String line) {
    // Remove only the "sub-task:" prefix
    return line.replaceFirst(RegExp(r'^sub-task:'), '').trim();
  }
}

/// Result of document parsing
class DocumentParseResult {
  final bool success;
  final String? error;
  final List<ParsedTask> tasks;
  final String? fileName;

  DocumentParseResult({
    required this.success,
    this.error,
    required this.tasks,
    this.fileName,
  });
}

/// Parsed task from document
class ParsedTask {
  final String title;
  String description;
  final List<Subtask> subtasks;
  final int sourceLine;

  ParsedTask({
    required this.title,
    required this.description,
    required this.subtasks,
    required this.sourceLine,
  });
}
