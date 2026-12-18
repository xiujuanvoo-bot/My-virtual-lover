import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

final FlutterLocalNotificationsPlugin notificationsPlugin =
    FlutterLocalNotificationsPlugin();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
  const initSettings = InitializationSettings(android: androidInit);
  await notificationsPlugin.initialize(initSettings);
  runApp(const LocalCompanionApp());
}

class LocalCompanionApp extends StatelessWidget {
  const LocalCompanionApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Local Companion',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF7B5CFF)),
        useMaterial3: true,
      ),
      home: const CompanionHomePage(),
    );
  }
}

class ChatMessage {
  final String sender; // 'user' | 'ai'
  final String text;
  final String mood;
  final String timestamp;

  ChatMessage({
    required this.sender,
    required this.text,
    required this.mood,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
        'sender': sender,
        'text': text,
        'mood': mood,
        'timestamp': timestamp,
      };

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
        sender: json['sender'] ?? 'ai',
        text: json['text'] ?? '',
        mood: json['mood'] ?? 'calm',
        timestamp: json['timestamp'] ?? '',
      );
}

class MemoryCard {
  final String id;
  String title;
  String content;

  MemoryCard({required this.id, required this.title, required this.content});

  Map<String, dynamic> toJson() => {'id': id, 'title': title, 'content': content};

  factory MemoryCard.fromJson(Map<String, dynamic> json) => MemoryCard(
        id: json['id'] ?? UniqueKey().toString(),
        title: json['title'] ?? '',
        content: json['content'] ?? '',
      );
}

class LedgerEntry {
  final String id;
  final String category;
  final double amount;
  final String note;
  final String date;

  LedgerEntry({
    required this.id,
    required this.category,
    required this.amount,
    required this.note,
    required this.date,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'category': category,
        'amount': amount,
        'note': note,
        'date': date,
      };

  factory LedgerEntry.fromJson(Map<String, dynamic> json) => LedgerEntry(
        id: json['id'] ?? UniqueKey().toString(),
        category: json['category'] ?? '其他',
        amount: (json['amount'] ?? 0).toDouble(),
        note: json['note'] ?? '',
        date: json['date'] ?? '',
      );
}

class DiaryEntry {
  final String id;
  final String date;
  final String mood;
  final String content;

  DiaryEntry({
    required this.id,
    required this.date,
    required this.mood,
    required this.content,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date,
        'mood': mood,
        'content': content,
      };

  factory DiaryEntry.fromJson(Map<String, dynamic> json) => DiaryEntry(
        id: json['id'] ?? UniqueKey().toString(),
        date: json['date'] ?? '',
        mood: json['mood'] ?? 'calm',
        content: json['content'] ?? '',
      );
}

class CompanionHomePage extends StatefulWidget {
  const CompanionHomePage({super.key});

  @override
  State<CompanionHomePage> createState() => _CompanionHomePageState();
}

class _CompanionHomePageState extends State<CompanionHomePage> {
  int _currentTab = 0;

  // Settings & persona
  String _partnerName = '凛';
  String _userCallName = '你';
  String _stage = '暗恋期'; // 暗恋期 | 暧昧期 | 告白 | 恋爱中
  String _modelPath = '/storage/emulated/0/Download/models/Qwen2.5-3B-Instruct-Q4_K_M.gguf';
  String _currentMood = 'calm'; // calm | shy | happy | jealous | deep
  bool _notifyEnabled = true;

  // Sprite paths
  final Map<String, String?> _spritePaths = {
    'calm': null,
    'shy': null,
    'happy': null,
    'jealous': null,
    'deep': null,
  };

  // Data collections
  final List<ChatMessage> _messages = [];
  final List<MemoryCard> _memories = [];
  final List<LedgerEntry> _ledgers = [];
  final List<DiaryEntry> _diaries = [];

  final TextEditingController _chatController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _loadAllData();
  }

  String _nowString() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} '
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
  }

  String _todayString() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  Future<void> _loadAllData() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _partnerName = prefs.getString('partnerName') ?? '凛';
      _userCallName = prefs.getString('userCallName') ?? '你';
      _stage = prefs.getString('stage') ?? '暗恋期';
      _modelPath = prefs.getString('modelPath') ?? _modelPath;
      _currentMood = prefs.getString('currentMood') ?? 'calm';
      _notifyEnabled = prefs.getBool('notifyEnabled') ?? true;

      for (final mood in _spritePaths.keys) {
        _spritePaths[mood] = prefs.getString('sprite_$mood');
      }

      _messages
        ..clear()
        ..addAll(_decodeList(prefs.getString('messages'), ChatMessage.fromJson));
      _memories
        ..clear()
        ..addAll(_decodeList(prefs.getString('memories'), MemoryCard.fromJson));
      _ledgers
        ..clear()
        ..addAll(_decodeList(prefs.getString('ledgers'), LedgerEntry.fromJson));
      _diaries
        ..clear()
        ..addAll(_decodeList(prefs.getString('diaries'), DiaryEntry.fromJson));

      if (_memories.isEmpty) {
        _memories.addAll([
          MemoryCard(
            id: 'm1',
            title: '作息偏好',
            content: '喜欢早睡早起，晚上安静独处。',
          ),
          MemoryCard(
            id: 'm2',
            title: '本地模型',
            content: '目标使用 Qwen2.5-3B-Instruct-Q4_K_M.gguf 离线运行。',
          ),
        ]);
      }

      if (_messages.isEmpty) {
        _messages.add(
          ChatMessage(
            sender: 'ai',
            text: '（壳子已就绪 · 当前阶段：$_stage）我在。今天想聊点什么，还是先看看记账和日记？',
            mood: 'calm',
            timestamp: _nowString(),
          ),
        );
      }
    });
  }

  List<T> _decodeList<T>(String? raw, T Function(Map<String, dynamic>) factory) {
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded.map((e) => factory(Map<String, dynamic>.from(e as Map))).toList();
  }

  Future<void> _saveAllData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('partnerName', _partnerName);
    await prefs.setString('userCallName', _userCallName);
    await prefs.setString('stage', _stage);
    await prefs.setString('modelPath', _modelPath);
    await prefs.setString('currentMood', _currentMood);
    await prefs.setBool('notifyEnabled', _notifyEnabled);

    for (final entry in _spritePaths.entries) {
      if (entry.value != null) {
        await prefs.setString('sprite_${entry.key}', entry.value!);
      }
    }

    await prefs.setString('messages', jsonEncode(_messages.map((e) => e.toJson()).toList()));
    await prefs.setString('memories', jsonEncode(_memories.map((e) => e.toJson()).toList()));
    await prefs.setString('ledgers', jsonEncode(_ledgers.map((e) => e.toJson()).toList()));
    await prefs.setString('diaries', jsonEncode(_diaries.map((e) => e.toJson()).toList()));
  }

  Future<void> _showLocalNotification(String title, String body) async {
    if (!_notifyEnabled) return;
    const androidDetails = AndroidNotificationDetails(
      'companion_channel',
      'Companion Notifications',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
    );
    const details = NotificationDetails(android: androidDetails);
    await notificationsPlugin.show(1, title, body, details);
  }

  String _detectMood(String input) {
    if (input.contains('害羞') || input.contains('脸红')) return 'shy';
    if (input.contains('开心') || input.contains('哈哈') || input.contains('喜欢')) return 'happy';
    if (input.contains('吃醋') || input.contains('别人')) return 'jealous';
    if (input.contains('告白') || input.contains('晚安') || input.contains('累')) return 'deep';
    return 'calm';
  }

  Future<void> _sendMessage() async {
    final text = _chatController.text.trim();
    if (text.isEmpty) return;
    _chatController.clear();

    final userMsg = ChatMessage(
      sender: 'user',
      text: text,
      mood: _currentMood,
      timestamp: _nowString(),
    );

    // Optional quick ledger parse if user writes "记账 餐饮 15 奶茶"
    if (text.startsWith('记账')) {
      final parts = text.split(RegExp(r'\s+'));
      final category = parts.length > 1 ? parts[1] : '日常';
      final amount = parts.length > 2 ? double.tryParse(parts[2]) ?? 0 : 0;
      final note = parts.length > 3 ? parts.sublist(3).join(' ') : text;
      if (amount > 0) {
        _ledgers.insert(
          0,
          LedgerEntry(
            id: UniqueKey().toString(),
            category: category,
            amount: amount.toDouble(),
            note: note,
            date: _todayString(),
          ),
        );
      }
    }

    final mood = _detectMood(text);
    final modelExists = File(_modelPath).existsSync();
    final replyText = _stage == '告白'
        ? '$_userCallName，从最开始注意到你到现在，我其实一直想认真问你一句：愿不愿意让我陪着你？'
        : '（本地引擎占位回复 · $_stage）收到你的消息了。${modelExists ? '已检测到模型文件。' : '尚未检测到本地 .gguf 文件，可先在设置里确认路径。'}';

    final aiMsg = ChatMessage(
      sender: 'ai',
      text: replyText,
      mood: mood,
      timestamp: _nowString(),
    );

    setState(() {
      _messages.addAll([userMsg, aiMsg]);
      _currentMood = mood;
    });

    await _saveAllData();
    await _showLocalNotification(_partnerName, replyText);
  }

  Future<void> _pickSprite(String mood) async {
    final picked = await _picker.pickImage(source: ImageSource.gallery);
    if (picked == null) return;
    setState(() {
      _spritePaths[mood] = picked.path;
      _currentMood = mood;
    });
    await _saveAllData();
  }

  Future<void> _exportJsonBackup() async {
    final payload = {
      'exportedAt': _nowString(),
      'partnerName': _partnerName,
      'userCallName': _userCallName,
      'stage': _stage,
      'modelPath': _modelPath,
      'memories': _memories.map((e) => e.toJson()).toList(),
      'ledgers': _ledgers.map((e) => e.toJson()).toList(),
      'diaries': _diaries.map((e) => e.toJson()).toList(),
      'messages': _messages.map((e) => e.toJson()).toList(),
    };
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/companion_backup_${DateTime.now().millisecondsSinceEpoch}.json');
    await file.writeAsString(const JsonEncoder.withIndent('  ').convert(payload));
    await Share.shareXFiles([XFile(file.path)], text: 'Local Companion JSON Backup');
  }

  Future<void> _importJsonBackup() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (result == null || result.files.single.path == null) return;
    final raw = await File(result.files.single.path!).readAsString();
    final data = jsonDecode(raw) as Map<String, dynamic>;

    setState(() {
      _partnerName = data['partnerName'] ?? _partnerName;
      _userCallName = data['userCallName'] ?? _userCallName;
      _stage = data['stage'] ?? _stage;
      _modelPath = data['modelPath'] ?? _modelPath;

      _memories
        ..clear()
        ..addAll(_decodeList(jsonEncode(data['memories'] ?? []), MemoryCard.fromJson));
      _ledgers
        ..clear()
        ..addAll(_decodeList(jsonEncode(data['ledgers'] ?? []), LedgerEntry.fromJson));
      _diaries
        ..clear()
        ..addAll(_decodeList(jsonEncode(data['diaries'] ?? []), DiaryEntry.fromJson));
      _messages
        ..clear()
        ..addAll(_decodeList(jsonEncode(data['messages'] ?? []), ChatMessage.fromJson));
    });
    await _saveAllData();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('JSON 备份已导入')));
  }

  Widget _buildSpriteBox() {
    final path = _spritePaths[_currentMood];
    return Container(
      height: 150,
      width: double.infinity,
      margin: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
      ),
      child: path != null && File(path).existsSync()
          ? ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.file(File(path), fit: BoxFit.cover),
            )
          : Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.face_retouching_natural, size: 42),
                  const SizedBox(height: 6),
                  Text('立绘占位 · 情绪: $_currentMood · 阶段: $_stage'),
                ],
              ),
            ),
    );
  }

  Widget _buildChatTab() {
    return Column(
      children: [
        _buildSpriteBox(),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: _messages.length,
            itemBuilder: (context, index) {
              final m = _messages[index];
              final isUser = m.sender == 'user';
              return Align(
                alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  padding: const EdgeInsets.all(12),
                  constraints: const BoxConstraints(maxWidth: 300),
                  decoration: BoxDecoration(
                    color: isUser
                        ? Theme.of(context).colorScheme.primaryContainer
                        : Theme.of(context).colorScheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(m.text),
                      const SizedBox(height: 4),
                      Text(
                        '${m.timestamp} · ${m.mood}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _chatController,
                    decoration: const InputDecoration(
                      hintText: '输入消息，或用「记账 餐饮 15 奶茶」',
                      border: OutlineInputBorder(),
                    ),
                    onSubmitted: (_) => _sendMessage(),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _sendMessage,
                  icon: const Icon(Icons.send),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMemoriesAndDiaryTab() {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('记忆卡片', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            FilledButton.tonalIcon(
              onPressed: () => _showMemoryDialog(),
              icon: const Icon(Icons.add),
              label: const Text('新增'),
            ),
          ],
        ),
        ..._memories.map(
          (card) => Card(
            child: ListTile(
              title: Text(card.title),
              subtitle: Text(card.content),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit),
                    onPressed: () => _showMemoryDialog(existing: card),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      setState(() => _memories.removeWhere((e) => e.id == card.id));
                      await _saveAllData();
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('日记本', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            FilledButton.tonalIcon(
              onPressed: _showDiaryDialog,
              icon: const Icon(Icons.edit_note),
              label: const Text('写日记'),
            ),
          ],
        ),
        ..._diaries.map(
          (d) => Card(
            child: ListTile(
              title: Text('${d.date} · ${d.mood}'),
              subtitle: Text(d.content),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLedgerTab() {
    final total = _ledgers.fold<double>(0, (sum, item) => sum + item.amount);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('累计支出：${total.toStringAsFixed(2)}',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              FilledButton.icon(
                onPressed: _showLedgerDialog,
                icon: const Icon(Icons.add),
                label: const Text('记一笔'),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: _ledgers.length,
            itemBuilder: (context, index) {
              final item = _ledgers[index];
              return ListTile(
                title: Text('${item.category} · ${item.amount.toStringAsFixed(2)}'),
                subtitle: Text('${item.date} ${item.note}'),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSettingsTab() {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        const Text('人设与阶段', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        TextFormField(
          initialValue: _partnerName,
          decoration: const InputDecoration(labelText: 'TA 的名字', border: OutlineInputBorder()),
          onChanged: (v) {
            _partnerName = v;
            _saveAllData();
          },
        ),
        const SizedBox(height: 8),
        TextFormField(
          initialValue: _userCallName,
          decoration: const InputDecoration(labelText: '对你的称呼', border: OutlineInputBorder()),
          onChanged: (v) {
            _userCallNam
