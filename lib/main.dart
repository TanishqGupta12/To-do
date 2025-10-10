import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:todo_app/models.dart';
import 'package:todo_app/screens/home_screen.dart';
import 'package:todo_app/services/notification_service.dart';



void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Initialize Hive with a custom path to avoid conflicts
  await Hive.initFlutter('hive_data');
  
  // Database version - increment this when schema changes
  const int databaseVersion = 6; // Incremented after adding completedAt field to Subtask
  
  // Initialize notification service
  await NotificationService().initialize();

  // Register adapters
  if (!Hive.isAdapterRegistered(0)) {
    Hive.registerAdapter(CategoryAdapter());
  }
  if (!Hive.isAdapterRegistered(1)) {
    Hive.registerAdapter(PriorityAdapter());
  }
  if (!Hive.isAdapterRegistered(2)) {
    Hive.registerAdapter(StatusAdapter());
  }
  if (!Hive.isAdapterRegistered(3)) {
    Hive.registerAdapter(SubtaskAdapter());
  }
  if (!Hive.isAdapterRegistered(4)) {
    Hive.registerAdapter(AttachmentAdapter());
  }
  if (!Hive.isAdapterRegistered(5)) {
    Hive.registerAdapter(TaskAdapter());
  }

  // Check database version and handle schema changes
  try {
    final versionBox = await Hive.openBox('app_version');
    final storedVersion = versionBox.get('database_version', defaultValue: 1);
    
    if (storedVersion < databaseVersion) {
      print('Database schema changed (v$storedVersion -> v$databaseVersion), recreating...');
      // Delete old database
      await Hive.deleteBoxFromDisk('tasks');
      // Update version
      await versionBox.put('database_version', databaseVersion);
      print('Database recreated for version $databaseVersion');
    }
    await versionBox.close();
  } catch (e) {
    print('Error checking database version: $e');
  }

  // Open tasks box with robust error handling for schema changes
  try {
    if (!Hive.isBoxOpen('tasks')) {
      await Hive.openBox<Task>('tasks');
    }
  } catch (e) {
    print('Database schema changed, recreating database...');
    try {
      // Delete the old database to handle schema changes
      await Hive.deleteBoxFromDisk('tasks');
      await Hive.openBox<Task>('tasks');
      print('Database recreated successfully');
    } catch (e2) {
      print('Error recreating database: $e2');
      // Last resort - try to open anyway
      try {
        await Hive.openBox<Task>('tasks');
      } catch (e3) {
        print('Critical error opening database: $e3');
      }
    }
  }

  runApp(const ToDoApp());
}

class ToDoApp extends StatelessWidget {
  const ToDoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Todo App',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF6366F1), // Modern indigo
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        fontFamily: 'Inter',
        textTheme: const TextTheme(
          titleLarge: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
          ),
          titleMedium: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.3,
          ),
          bodyLarge: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w400,
          ),
          bodyMedium: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w400,
          ),
        ),
        appBarTheme: AppBarTheme(
          centerTitle: true,
          elevation: 0,
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          titleTextStyle: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        cardTheme: CardThemeData(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          color: Colors.white,
          shadowColor: Colors.black.withOpacity(0.1),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
            shadowColor: Colors.transparent,
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: Colors.grey[200]!),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: Colors.grey[200]!),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Color(0xFF6366F1), width: 2),
          ),
          filled: true,
          fillColor: Colors.grey[50],
          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          labelStyle: TextStyle(
            color: Colors.grey[600],
            fontWeight: FontWeight.w500,
          ),
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(16)),
          ),
        ),
      ),
      home: const HomeScreen(),
    );
  }
}