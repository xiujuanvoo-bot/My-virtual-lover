import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const YumeliApp());
}

class YumeliApp extends StatelessWidget {
  const YumeliApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Yumeli',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF7B2CBF)),
        useMaterial3: true,
      ),
      home: const CompanionHomePage(),
    );
  }
}

class CompanionHomePage extends StatefulWidget {
  const CompanionHomePage({super.key});

  @override
  State<CompanionHomePage> createState() => _CompanionHomePageState();
}

class _CompanionHomePageState extends State<CompanionHomePage> {
  int _currentTab = 0;
  String _userCallName = '你';
  String _currentMood = 'calm';
  final TextEditingController _chatController = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  final List<String> _moods = ['calm', 'shy', 'happy', 'jealous', 'deep'];
  final Map<String, String> _sprites = {};
  final List> _messages = [
    {'role': 'ai', 'text': '我在这里，今天想聊什么？'},
  ];
  final List<String> _memories = [];
  final List<String> _diaries = [];
  final List<String> _ledgers = [];

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _userCallName = prefs.getString('user_call_name') ?? '你';
      for (final mood in _moods) {
        final path = prefs.getString('sprite_$mood');
        if (path != null && path.isNotEmpty) _sprites[mood] = path;
      }
      _memories
        ..clear()
        ..addAll(prefs.getStringList('memories') ?? const <String>[]);
      _diaries
        ..clear()
        ..addAll(prefs.getStringList('diaries') ?? const <String>[]);
      _ledgers
        ..clear()
        ..addAll(prefs.getStringList('ledgers') ?? const <String>[]);
    });
  }

  Future<void> _savePrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_call_name', _userCallName);
    for (final mood in _moods) {
      await prefs.setString('sprite_$mood', _sprites[mood] ?? '');
    }
    await prefs.setStringList('memories', _memories);
    await prefs.setStringList('diaries', _diaries);
    await prefs.setStringList('ledgers', _ledgers);
  }

  Future<void> _pickSprite(String mood) async {
    final file = await _picker.pickImage(source: ImageSource.gallery);
    if (file == null || !mounted) return;
    setState(() {
      _sprites[mood] = file.path;
      _currentMood = mood;
    });
    await _savePrefs();
  }

  void _sendMessage() {
    final text = _chatController.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _messages.add({'role': 'user', 'text': text});
      _messages.add({'role': 'ai', 'text': '收到，$_userCallName。关于“$text”，我记下了。'});
      _chatController.clear();
    });
  }

  Future<void> _addTextItem(String title, List<String> target) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()), child: const Text('保存')),
        ],
      ),
    );
    controller.dispose();
    if (result != null && result.isNotEmpty) {
      setState(() => target.insert(0, result));
      await _savePrefs();
    }
  }

  Future<void> _showBackupDialog() async {
    final backupText = jsonEncode({
      'userCallName': _userCallName,
      'sprites': _sprites,
      'memories': _memories,
      'diaries': _diaries,
      'ledgers': _ledgers,
    });
    final controller = TextEditingController(text: backupText);
    final raw = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('导出 / 导入 JSON 备份'),
        content: TextField(controller: controller, maxLines: 8),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('关闭')),
          FilledButton(onPressed: () => Navigator.pop(ctx, controller.text), child: const Text('覆盖导入')),
        ],
      ),
    );
    controller.dispose();
    if (raw == null || raw.trim().isEmpty) return;
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _userCallName = (data['userCallName'] as String?) ?? _userCallName;
        _memories
          ..clear()
          ..addAll(List<String>.from((data['memories'] as List?) ?? const <String>[]));
        _diaries
          ..clear()
          ..addAll(List<String>.from((data['diaries'] as List?) ?? const <String>[]));
        _ledgers
          ..clear()
          ..addAll(List<String>.from((data['ledgers'] as List?) ?? const <String>[]));
      });
      await _savePrefs();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('JSON 格式不正确')));
    }
  }

  Widget _buildSpritePreview() {
    final path = _sprites[_currentMood];
    final hasFile = path != null && path.isNotEmpty && File(path).existsSync();
    return Container(
      height: 180,
      width: double.infinity,
      margin: const EdgeInsets.all(12),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: Colors.black12),
      clipBehavior: Clip.antiAlias,
      child: hasFile
          ? Image.file(File(path), fit: BoxFit.cover)
          : Center(child: Text('当前立绘状态：$_currentMood（可在设置绑定）')),
    );
  }

  Widget _buildChatTab() {
    return Column(
      children: [
        _buildSpritePreview(),
        Expanded(
          child: ListView.builder(
            itemCount: _messages.length,
            itemBuilder: (_, i) {
              final msg = _messages[i];
              final isUser = msg['role'] == 'user';
              return Align(
                alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isUser ? const Color(0xFFE9D8FD) : const Color(0xFFF1F3F5),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(msg['text'] ?? ''),
                ),
              );
            },
          ),
        ),
        Row(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: TextField(
                  controller: _chatController,
                  decoration: const InputDecoration(hintText: '输入消息...', border: OutlineInputBorder()),
                  onSubmitted: (_) => _sendMessage(),
                ),
              ),
            ),
            IconButton(onPressed: _sendMessage, icon: const Icon(Icons.send)),
          ],
        ),
      ],
    );
  }

  Widget _buildListTab(String title, List<String> items, String buttonText) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton.icon(
            onPressed: () => _addTextItem(title, items),
            icon: const Icon(Icons.add),
            label: Text(buttonText),
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: items.length,
            itemBuilder: (_, i) => ListTile(title: Text(items[i])),
          ),
        ),
      ],
    );
  }

  Widget _buildSettingsTab() {
    final nameController = TextEditingController(text: _userCallName);
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        TextField(
          controller: nameController,
          decoration: const InputDecoration(labelText: '对你的称呼', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: () async {
            final value = nameController.text.trim();
            setState(() => _userCallName = value.isEmpty ? '你' : value);
            await _savePrefs();
          },
          child: const Text('保存称呼'),
        ),
        const Divider(height: 24),
        const Text('差分立绘绑定'),
        ..._moods.map(
          (mood) => ListTile(
            title: Text('情绪：$mood'),
            subtitle: Text(_sprites[mood] ?? '未绑定'),
            trailing: TextButton(onPressed: () => _pickSprite(mood), child: const Text('选图')),
          ),
        ),
        const Divider(height: 24),
        OutlinedButton(onPressed: _showBackupDialog, child: const Text('导出 / 导入 JSON 备份')),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _buildChatTab(),
      _buildListTab('新增记忆', _memories, '添加记忆'),
      _buildListTab('新增日记', _diaries, '写日记'),
      _buildListTab('新增记账', _ledgers, '记一笔'),
      _buildSettingsTab(),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Yumeli')),
      body: pages[_currentTab],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentTab,
        onDestinationSelected: (idx) => setState(() => _currentTab = idx),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.chat), label: '聊天'),
          NavigationDestination(icon: Icon(Icons.bookmark), label: '记忆'),
          NavigationDestination(icon: Icon(Icons.book), label: '日记'),
          NavigationDestination(icon: Icon(Icons.receipt), label: '记账'),
          NavigationDestination(icon: Icon(Icons.settings), label: '设置'),
        ],
      ),
    );
  }
}
