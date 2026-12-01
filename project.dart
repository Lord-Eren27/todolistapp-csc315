import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Hive.initFlutter();
  await Hive.openBox('tasks');
  runApp(const TodoApp());
}

class TodoApp extends StatelessWidget {
  const TodoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: "Suleimans's ToDo",
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.deepPurple,
      ),
      home: const TodoPage(),
    );
  }
}

class Task {
  final dynamic key;
  String title;
  bool isDone;

  Task({this.key, required this.title, required this.isDone});

  Map<String, dynamic> toMap() => {
        'title': title,
        'isDone': isDone,
      };

  factory Task.fromMap(dynamic key, Map<dynamic, dynamic> data) {
    return Task(
      key: key,
      title: data['title']?.toString() ?? '',
      isDone: data['isDone'] == true,
    );
  }
}

enum TaskFilter { all, active, completed }

class TodoPage extends StatefulWidget {
  const TodoPage({super.key});

  @override
  State<TodoPage> createState() => _TodoPageState();
}

class _TodoPageState extends State<TodoPage> {
  final Box<dynamic> tasksBox = Hive.box<dynamic>('tasks');
  final TextEditingController taskController = TextEditingController();
  TaskFilter selectedFilter = TaskFilter.all;

  @override
  void dispose() {
    taskController.dispose();
    super.dispose();
  }

  void addTask(String value) {
    final title = value.trim();
    if (title.isEmpty) return;

    tasksBox.add(Task(title: title, isDone: false).toMap());
    taskController.clear();
  }

  void toggleTask(Task task) {
    task.isDone = !task.isDone;
    tasksBox.put(task.key, task.toMap());
  }

  Future<void> editTask(Task task) async {
    final editor = TextEditingController(text: task.title);

    final newTitle = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit task'),
        content: TextField(
          controller: editor,
          autofocus: true,
          textInputAction: TextInputAction.done,
          onSubmitted: (value) => Navigator.pop(dialogContext, value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, editor.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    editor.dispose();

    if (newTitle == null) return;

    final trimmedTitle = newTitle.trim();
    if (trimmedTitle.isEmpty) return;

    task.title = trimmedTitle;
    tasksBox.put(task.key, task.toMap());
  }

  void deleteTask(Task task) {
    final savedTask = task.toMap();
    final taskKey = task.key;

    tasksBox.delete(taskKey);

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('"${task.title}" deleted'),
          action: SnackBarAction(
            label: 'UNDO',
            onPressed: () => tasksBox.put(taskKey, savedTask),
          ),
        ),
      );
  }

  void clearCompletedTasks() {
    final completedKeys = tasksBox.keys.where((key) {
      final data = tasksBox.get(key);
      return data is Map && data['isDone'] == true;
    }).toList();

    tasksBox.deleteAll(completedKeys);
  }

  String filterLabel(TaskFilter filter) {
    switch (filter) {
      case TaskFilter.all:
        return 'All';
      case TaskFilter.active:
        return 'Active';
      case TaskFilter.completed:
        return 'Done';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Cipher's ToDo"),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Clear completed',
            icon: const Icon(Icons.cleaning_services_outlined),
            onPressed: clearCompletedTasks,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: taskController,
                    textInputAction: TextInputAction.done,
                    onSubmitted: addTask,
                    decoration: const InputDecoration(
                      hintText: 'Add a new task',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () => addTask(taskController.text),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(52, 52),
                  ),
                  child: const Icon(Icons.add),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: TaskFilter.values.map((filter) {
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(filterLabel(filter)),
                    selected: selectedFilter == filter,
                    onSelected: (_) {
                      setState(() => selectedFilter = filter);
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          Expanded(
            child: ValueListenableBuilder<Box<dynamic>>(
              valueListenable: tasksBox.listenable(),
              builder: (context, box, _) {
                final allTasks = box.keys
                    .map((key) {
                      final data = box.get(key);
                      if (data is! Map) return null;
                      return Task.fromMap(key, data);
                    })
                    .whereType<Task>()
                    .toList()
                    .reversed
                    .toList();

                final visibleTasks = allTasks.where((task) {
                  switch (selectedFilter) {
                    case TaskFilter.active:
                      return !task.isDone;
                    case TaskFilter.completed:
                      return task.isDone;
                    case TaskFilter.all:
                      return true;
                  }
                }).toList();

                if (visibleTasks.isEmpty) {
                  return Center(
                    child: Text(
                      allTasks.isEmpty ? 'No tasks yet' : 'Nothing here',
                      style: const TextStyle(fontSize: 16),
                    ),
                  );
                }

                final remainingCount =
                    allTasks.where((task) => !task.isDone).length;

                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '$remainingCount of ${allTasks.length} remaining',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        itemCount: visibleTasks.length,
                        itemBuilder: (context, index) {
                          final task = visibleTasks[index];

                          return Dismissible(
                            key: ValueKey(task.key),
                            direction: DismissDirection.endToStart,
                            background: Container(
                              color: Colors.red,
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.only(right: 20),
                              child: const Icon(
                                Icons.delete,
                                color: Colors.white,
                              ),
                            ),
                            onDismissed: (_) => deleteTask(task),
                            child: ListTile(
                              onTap: () => editTask(task),
                              leading: Checkbox(
                                value: task.isDone,
                                onChanged: (_) => toggleTask(task),
                              ),
                              title: Text(
                                task.title,
                                style: TextStyle(
                                  decoration: task.isDone
                                      ? TextDecoration.lineThrough
                                      : TextDecoration.none,
                                  color: task.isDone ? Colors.grey : null,
                                ),
                              ),
                              trailing: IconButton(
                                tooltip: 'Delete task',
                                icon: const Icon(
                                  Icons.delete,
                                  color: Colors.red,
                                ),
                                onPressed: () => deleteTask(task),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
