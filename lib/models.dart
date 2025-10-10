import 'package:hive/hive.dart';

part 'models.g.dart';

/// Category for tasks (e.g., Work, Personal, Study, etc.)


@HiveType(typeId: 0)
class Category {
  @HiveField(0)
  String name;

  Category(this.name);
}

/// Priority levels for tasks
@HiveType(typeId: 1)
enum Priority {
  @HiveField(0)
  low,

  @HiveField(1)
  medium,

  @HiveField(2)
  high,
}

/// Task status
@HiveType(typeId: 2)
enum Status {
  @HiveField(0)
  pending,

  @HiveField(1)
  todo,

  @HiveField(2)
  inProgress,

  @HiveField(3)
  done,
}

/// Subtask model
@HiveType(typeId: 3)
class Subtask {
  @HiveField(0)
  String title;

  @HiveField(1)
  bool isCompleted;

  @HiveField(2)
  DateTime? completedAt;

  Subtask(this.title, {this.isCompleted = false, this.completedAt});
}

/// Attachment model
@HiveType(typeId: 4)
class Attachment {
  @HiveField(0)
  String filePath;

  @HiveField(1)
  String fileName;

  Attachment(this.filePath, this.fileName);
}

/// Main Task model
@HiveType(typeId: 5)
class Task {
  @HiveField(0)
  String title;

  @HiveField(1)
  String description;

  @HiveField(2)
  Category category;

  @HiveField(3)
  Priority priority;

  @HiveField(4)
  Status status;

  @HiveField(5)
  DateTime? dueDate;

  @HiveField(6)
  List<Subtask> subtasks;

  @HiveField(7)
  List<Attachment> attachments;

  @HiveField(8)
  String? recurring; // "daily", "weekly", "monthly" etc.

  @HiveField(9)
  List<String>? selectedDays; // ["monday", "tuesday", etc.]

  @HiveField(10)
  bool? enableNotification; // Enable/disable notifications

  @HiveField(11)
  DateTime? notificationTime; // Custom notification time


  @HiveField(12)
  bool? enableAlarm; // Enable/disable task completion alarm

  @HiveField(13)
  int? alarmHours; // Alarm hours (0-23)

  @HiveField(14)
  int? alarmMinutes; // Alarm minutes (0-59)

  @HiveField(15)
  DateTime? taskStartTime; // When task was started


  Task({
    required this.title,
    required this.description,
    required this.category,
    this.priority = Priority.medium,
    this.status = Status.todo,
    this.dueDate,
    this.subtasks = const [],
    this.attachments = const [],
    this.recurring,
    this.selectedDays,
    this.enableNotification,
    this.notificationTime,
    this.enableAlarm,
    this.alarmHours,
    this.alarmMinutes,
    this.taskStartTime,
  });
}
