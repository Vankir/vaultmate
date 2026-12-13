import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:obsi/src/core/tasks/task_manager.dart';
import 'package:obsi/src/screens/inbox_tasks/cubit/inbox_tasks_cubit.dart';
import 'package:obsi/src/screens/settings/settings_controller.dart';
import 'package:obsi/src/screens/settings/settings_service.dart';
import 'package:path/path.dart' as p;

import '../../../in_memory_tasks_file_storage.dart';

class MockSettingsController extends Mock implements SettingsController {
  @override
  String? get vaultDirectory => '/';

  @override
  String get dateTemplate => 'yyyy-MM-dd';

  @override
  bool get showOverdueOnly => false;

  @override
  SortMode get sortMode => SortMode.none;

  @override
  ViewMode get viewMode => ViewMode.grouped;

  @override
  bool get includeDueTasksInToday => true;

  @override
  String get globalTaskFilter => '';

  @override
  bool get swipeHintShownToday => true;

  @override
  bool get swipeHintShownInbox => true;
}

/// Counts how many scans the cubit actually starts.
class CountingTaskManager extends TaskManager {
  CountingTaskManager(super.storage);

  int loadCalls = 0;

  @override
  Future loadTasks(String path,
      {String taskFilter = "", String taskNotePath = ""}) {
    loadCalls++;
    return super.loadTasks(path,
        taskFilter: taskFilter, taskNotePath: taskNotePath);
  }
}

void main() {
  setUp(() {
    SettingsController.setInstance(MockSettingsController());
  });

  Future<(CountingTaskManager, InboxTasksCubit)> setUpCubit() async {
    var storage = InMemoryTasksFileStorage();
    await storage
        .getFile('/fileA.md')
        .writeAsString('- [ ] buy milk\n- [ ] call mom\n');
    var manager = CountingTaskManager(storage);
    await manager.loadTasks(p.dirname('/fileA.md'));
    var cubit = InboxTasksCubit(manager, false);
    await Future.delayed(Duration.zero);
    return (manager, cubit);
  }

  // Re-entrancy of refreshTasks(): concurrent scans race each other and the
  // last emitter decides what the user sees, which is how the loading spinner
  // ended up covering a perfectly loaded list on a large vault.
  group('InboxTasksCubit refreshTasks re-entrancy', () {
    test('does not start a second scan while one is running', () async {
      var (manager, cubit) = await setUpCubit();
      expect(cubit.state, isA<InboxTasksList>());

      manager.status = TaskManagerStatus.loading;
      var alreadyRunning = manager.loadCalls;

      cubit.refreshTasks();
      cubit.refreshTasks();

      expect(manager.loadCalls, alreadyRunning,
          reason: 'a scan is in flight, no second loadTasks may start');
      expect(cubit.state, isA<InboxTasksList>(),
          reason: 'the loaded list must stay on screen, not be replaced by '
              'the spinner');

      await cubit.close();
    });

    test('runs the reload queued during a scan once the scan finishes',
        () async {
      var (manager, cubit) = await setUpCubit();

      manager.status = TaskManagerStatus.loading;
      cubit.refreshTasks();
      var afterQueue = manager.loadCalls;

      // The running scan completes and notifies its listeners.
      manager.status = TaskManagerStatus.loaded;
      cubit.tasksChangedListener();
      await Future.delayed(Duration.zero);
      await Future.delayed(Duration.zero);

      expect(manager.loadCalls, greaterThan(afterQueue),
          reason: 'a settings change during a scan must be re-run, not dropped');

      await cubit.close();
    });
    test('a reload does not blank an empty list', () async {
      var storage = InMemoryTasksFileStorage();
      await storage.getFile('/notes.md').writeAsString('# just a note\n');
      var manager = CountingTaskManager(storage);
      await manager.loadTasks(p.dirname('/notes.md'));
      var cubit = InboxTasksCubit(manager, false);
      await Future.delayed(Duration.zero);
      await Future.delayed(Duration.zero);

      expect(cubit.state, isA<InboxTasksList>());
      expect((cubit.state as InboxTasksList).tasks, isEmpty);

      cubit.refreshTasks();

      expect(cubit.state, isA<InboxTasksList>(),
          reason: 'a view with nothing in it must not fall back to the '
              'spinner on every reload, or it never settles (#71)');

      await cubit.close();
    });
  });
}
