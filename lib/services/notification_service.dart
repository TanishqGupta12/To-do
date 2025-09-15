import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz;
import 'dart:io' show Platform;
import 'package:todo_app/models.dart' hide Priority;
import 'package:flutter_local_notifications/src/platform_specifics/android/enums.dart' as android;

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _notifications = FlutterLocalNotificationsPlugin();

  Future<void> initialize() async {
    try {
      // Initialize timezone only once
      if (!tz.timeZoneDatabase.isInitialized) {
        tz.initializeTimeZones();
      }
      
      // Android initialization settings
      const AndroidInitializationSettings androidSettings = AndroidInitializationSettings(
        '@mipmap/ic_launcher',
      );
      
      // iOS initialization settings
      const DarwinInitializationSettings iosSettings = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
        requestCriticalPermission: false,
      );
      
      // Linux initialization settings
      const LinuxInitializationSettings linuxSettings = LinuxInitializationSettings(
        defaultActionName: 'Open notification',
      );
      
      const InitializationSettings settings = InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
        linux: linuxSettings,
      );

      final bool? initialized = await _notifications.initialize(settings);
      print('Debug: Notification service initialized: $initialized');
      
      // Request permissions
      await requestPermissions();
    } catch (e) {
      print('Debug: Failed to initialize notification service: $e');
    }
  }

  Future<void> requestPermissions() async {
    try {
      if (Platform.isAndroid) {
        final androidPlugin = _notifications.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        
        // Request notification permission
        final bool? notificationPermission = await androidPlugin?.requestNotificationsPermission();
        print('Debug: Android notification permission: $notificationPermission');
        
        // Request exact alarm permission (for Android 12+)
        final bool? exactAlarmPermission = await androidPlugin?.requestExactAlarmsPermission();
        print('Debug: Android exact alarm permission: $exactAlarmPermission');
        
        // Check if we can schedule exact alarms
        final bool? canScheduleExactAlarms = await androidPlugin?.canScheduleExactNotifications();
        print('Debug: Android can schedule exact alarms: $canScheduleExactAlarms');
      }
      
      if (Platform.isIOS) {
        final iosPlugin = _notifications
            .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
        
        final bool? permissions = await iosPlugin?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
          critical: false,
        );
        print('Debug: iOS notification permissions: $permissions');
      }
    } catch (e) {
      print('Debug: Error requesting notification permissions: $e');
    }
  }

  Future<bool> areNotificationsEnabled() async {
    try {
      if (Platform.isAndroid) {
        final androidPlugin = _notifications.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        return await androidPlugin?.areNotificationsEnabled() ?? false;
      } else if (Platform.isIOS) {
        // For iOS, we'll assume notifications are enabled if we can request permissions
        // The actual permission check is more complex and varies by iOS version
        return true;
      }
      return false;
    } catch (e) {
      print('Debug: Error checking notification permissions: $e');
      return false;
    }
  }

  Future<void> scheduleTaskNotification(Task task) async {
    if (task.enableNotification != true) {
      print('Debug: Notifications disabled for task: ${task.title}');
      return;
    }
    
    // Skip notifications on Linux due to platform limitations
    if (Platform.isLinux) {
      print('Debug: Notifications not supported on Linux platform');
      return;
    }
    
    // Check if notifications are enabled
    final bool notificationsEnabled = await areNotificationsEnabled();
    if (!notificationsEnabled) {
      print('Debug: Notifications not enabled, requesting permissions...');
      await requestPermissions();
      // Check again after requesting permissions
      final bool stillNotEnabled = await areNotificationsEnabled();
      if (!stillNotEnabled) {
        print('Debug: Notifications still not enabled after requesting permissions');
        return;
      }
    }
    
    print('Debug: Scheduling notification for task: ${task.title}');
    
    // Cancel existing notifications for this task
    await cancelTaskNotifications(task);
    
    // Case 1: Custom notification time only
    if (task.notificationTime != null && 
        (task.recurring == null || task.recurring!.isEmpty) && 
        (task.selectedDays == null || task.selectedDays!.isEmpty) && 
        task.dueDate == null) {
      await _scheduleCustomTimeNotification(task);
    }
    // Case 2: Custom date only (due date)
    else if (task.dueDate != null && 
             (task.recurring == null || task.recurring!.isEmpty) && 
             (task.selectedDays == null || task.selectedDays!.isEmpty)) {
      await _scheduleOneTimeNotification(task);
    }
    // Case 3: Recurring + selected days (with or without notification time)
    else if (task.recurring != null && task.recurring!.isNotEmpty && 
             task.selectedDays != null && task.selectedDays!.isNotEmpty) {
      await _scheduleRecurringNotification(task);
    }
    // Case 4: Selected days only (weekly notifications)
    else if (task.selectedDays != null && task.selectedDays!.isNotEmpty) {
      await _scheduleWeeklyNotification(task);
    }
    // Case 5: Recurring only (daily/monthly without specific days)
    else if (task.recurring != null && task.recurring!.isNotEmpty) {
      await _scheduleRecurringNotification(task);
    }
  }

  Future<void> _scheduleRecurringNotification(Task task) async {
    // Use custom notification time if set, otherwise use default time (9:00 AM)
    final notificationTime = task.notificationTime ?? DateTime(
      DateTime.now().year,
      DateTime.now().month,
      DateTime.now().day,
      9, // 9:00 AM default
      0, // 0 minutes
    );

    switch (task.recurring!.toLowerCase()) {
      case 'daily':
        await _scheduleDailyNotification(task, notificationTime);
        break;
      case 'weekly':
        await _scheduleWeeklyNotification(task, notificationTime);
        break;
      case 'monthly':
        await _scheduleMonthlyNotification(task, notificationTime);
        break;
    }
  }

  Future<void> _scheduleDailyNotification(Task task, DateTime notificationTime) async {
    // For daily notifications, we need to schedule for the next occurrence of this time
    final now = DateTime.now();
    DateTime scheduledDate = DateTime(
      now.year,
      now.month,
      now.day,
      notificationTime.hour,
      notificationTime.minute,
    );
    
    // If the time has already passed today, schedule for tomorrow
    if (scheduledDate.isBefore(now)) {
      scheduledDate = scheduledDate.add(const Duration(days: 1));
    }

    final tz.TZDateTime tzScheduledDate = tz.TZDateTime.from(scheduledDate, tz.local);

    await _notifications.zonedSchedule(
      task.hashCode, // Use task hash as unique ID
      'Daily Reminder: ${task.title}',
      task.description.isNotEmpty ? task.description : 'Don\'t forget to complete this task!',
      tzScheduledDate,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'daily_tasks',
            'Daily Task Reminders',
            channelDescription: 'Daily reminders for recurring tasks',
            importance: Importance.high,
            priority: android.Priority.high,
            icon: '@mipmap/ic_launcher',
            enableVibration: true,
            playSound: true,
            showWhen: true,
            enableLights: true,
            ledColor: Color(0xFF2196F3),
          ),
        iOS: DarwinNotificationDetails(
          sound: 'default',
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
        linux: LinuxNotificationDetails(
          urgency: LinuxNotificationUrgency.normal,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  Future<void> _scheduleWeeklyNotification(Task task, [DateTime? customTime]) async {
    if (task.selectedDays == null || task.selectedDays!.isEmpty) return;
    
    // Use custom notification time if set, otherwise use default time (9:00 AM)
    final notificationTime = customTime ?? task.notificationTime ?? DateTime(
      DateTime.now().year,
      DateTime.now().month,
      DateTime.now().day,
      9, // 9:00 AM default
      0, // 0 minutes
    );
    
    for (int i = 0; i < task.selectedDays!.length; i++) {
      final dayName = task.selectedDays![i].toLowerCase();
      final dayOfWeek = _getDayOfWeek(dayName);
      
      if (dayOfWeek != null) {
        final scheduledDate = _getNextWeekday(notificationTime, dayOfWeek);
        
        await _notifications.zonedSchedule(
          task.hashCode + i, // Unique ID for each day
          'Weekly Reminder: ${task.title}',
          '${_capitalizeFirst(dayName)} reminder: ${task.description.isNotEmpty ? task.description : 'Don\'t forget to complete this task!'}',
          tz.TZDateTime.from(scheduledDate, tz.local),
          const NotificationDetails(
            android: AndroidNotificationDetails(
              'weekly_tasks',
              'Weekly Task Reminders',
              channelDescription: 'Weekly reminders for tasks on specific days',
              importance: Importance.high,
              priority: android.Priority.high,
              icon: '@mipmap/ic_launcher',
            ),
            iOS: DarwinNotificationDetails(
              sound: 'default',
              presentAlert: true,
              presentBadge: true,
            ),
            linux: LinuxNotificationDetails(
              urgency: LinuxNotificationUrgency.normal,
            ),
          ),
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
          matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
        );
      }
    }
  }

  Future<void> _scheduleMonthlyNotification(Task task, DateTime notificationTime) async {
    final tz.TZDateTime scheduledDate = tz.TZDateTime.from(
      notificationTime,
      tz.local,
    );

    await _notifications.zonedSchedule(
      task.hashCode,
      'Monthly Reminder: ${task.title}',
      task.description.isNotEmpty ? task.description : 'Monthly task reminder!',
      scheduledDate,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'monthly_tasks',
          'Monthly Task Reminders',
          channelDescription: 'Monthly reminders for recurring tasks',
          importance: Importance.high,
          priority: android.Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
        iOS: DarwinNotificationDetails(
          sound: 'default',
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
        linux: LinuxNotificationDetails(
          urgency: LinuxNotificationUrgency.normal,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.dayOfMonthAndTime,
    );
  }

  Future<void> _scheduleOneTimeNotification(Task task) async {
    if (task.dueDate == null) return;
    
    // Schedule notification 1 hour before due date
    final notificationTime = task.dueDate!.subtract(const Duration(hours: 1));
    
    if (notificationTime.isAfter(DateTime.now())) {
      await _notifications.zonedSchedule(
        task.hashCode,
        'Task Due Soon: ${task.title}',
        'Your task is due in 1 hour: ${task.description.isNotEmpty ? task.description : 'Complete this task soon!'}',
        tz.TZDateTime.from(notificationTime, tz.local),
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'due_tasks',
            'Task Due Reminders',
            channelDescription: 'Reminders for tasks that are due soon',
            importance: Importance.high,
            priority: android.Priority.high,
            icon: '@mipmap/ic_launcher',
          ),
          iOS: DarwinNotificationDetails(
            sound: 'default',
            presentAlert: true,
            presentBadge: true,
          ),
          linux: LinuxNotificationDetails(
            urgency: LinuxNotificationUrgency.normal,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      );
    }
  }

  Future<void> cancelTaskNotifications(Task task) async {
    // Cancel all notifications for this task
    if (task.selectedDays != null && task.selectedDays!.isNotEmpty) {
      for (int i = 0; i < task.selectedDays!.length; i++) {
        await _notifications.cancel(task.hashCode + i);
      }
    } else {
      await _notifications.cancel(task.hashCode);
    }
  }

  Future<void> cancelAllNotifications() async {
    await _notifications.cancelAll();
  }

  Future<void> showScheduledNotifications() async {
    // Skip debug on Linux due to platform limitations
    if (Platform.isLinux) {
      print('Debug: Notification debugging not available on Linux platform');
      return;
    }
    
    try {
      final pendingNotifications = await _notifications.pendingNotificationRequests();
      print('Scheduled notifications: ${pendingNotifications.length}');
      for (final notification in pendingNotifications) {
        print('ID: ${notification.id}, Title: ${notification.title}');
      }
    } catch (e) {
      print('Debug: Cannot show scheduled notifications on this platform: $e');
    }
  }

  Future<void> showTestNotification() async {
    try {
      await _notifications.show(
        999, // Test notification ID
        'Test Notification',
        'Notifications are working correctly!',
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'test_channel',
            'Test Notifications',
            channelDescription: 'Test notifications to verify setup',
            importance: Importance.high,
            priority: android.Priority.high,
            icon: '@mipmap/ic_launcher',
            enableVibration: true,
            playSound: true,
          ),
          iOS: DarwinNotificationDetails(
            sound: 'default',
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        ),
      );
      print('Debug: Test notification sent successfully');
    } catch (e) {
      print('Debug: Failed to send test notification: $e');
    }
  }

  int? _getDayOfWeek(String dayName) {
    switch (dayName.toLowerCase()) {
      case 'sunday': return DateTime.sunday;
      case 'monday': return DateTime.monday;
      case 'tuesday': return DateTime.tuesday;
      case 'wednesday': return DateTime.wednesday;
      case 'thursday': return DateTime.thursday;
      case 'friday': return DateTime.friday;
      case 'saturday': return DateTime.saturday;
      default: return null;
    }
  }

  DateTime _getNextWeekday(DateTime from, int weekday) {
    final daysUntilWeekday = (weekday - from.weekday) % 7;
    return from.add(Duration(days: daysUntilWeekday == 0 ? 7 : daysUntilWeekday));
  }

  String _capitalizeFirst(String text) {
    if (text.isEmpty) return text;
    return text[0].toUpperCase() + text.substring(1);
  }

  Future<void> _scheduleCustomTimeNotification(Task task) async {
    if (task.notificationTime == null) {
      print('Debug: No notification time set for task: ${task.title}');
      return;
    }
    
    final notificationTime = task.notificationTime!;
    final now = DateTime.now();
    
    print('Debug: Notification time: ${notificationTime.toString()}');
    print('Debug: Current time: ${now.toString()}');
    
    // Only schedule if the notification time is in the future
    if (notificationTime.isBefore(now)) {
      print('Debug: Notification time is in the past, not scheduling');
      return;
    }
    
    try {
      final scheduledTime = tz.TZDateTime.from(notificationTime, tz.local);
      print('Debug: Scheduling notification for: ${scheduledTime.toString()}');
      
      await _notifications.zonedSchedule(
        task.hashCode,
        'Task Reminder: ${task.title}',
        task.description.isNotEmpty ? task.description : 'Don\'t forget to complete this task!',
        scheduledTime,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'custom_tasks',
            'Custom Task Reminders',
            channelDescription: 'Custom time reminders for tasks',
            importance: Importance.high,
            priority: android.Priority.high,
            icon: '@mipmap/ic_launcher',
            enableVibration: true,
            playSound: true,
          ),
          iOS: DarwinNotificationDetails(
            sound: 'default',
            presentAlert: true,
            presentBadge: true,
          ),
          linux: LinuxNotificationDetails(
            urgency: LinuxNotificationUrgency.normal,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      );
      print('Debug: Custom time notification scheduled successfully for ${task.title} at ${scheduledTime.toString()}');
    } catch (e) {
      print('Debug: Failed to schedule custom time notification: $e');
    }
  }
}
