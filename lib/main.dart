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
  int _tab = 0;
  String _name = '你';
  String _mood = 'calm';
  String _spritePath = '';
  final _input = TextEditingController();
  final _picker = ImagePicker();
  final _msgs = <String>['Yumeli 已上线，今天想聊什么？'];
  final _notes = <String>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _name = p.getString('name') ?? '你';
      _mood = p.getString('mood') ?? 'calm';
      _spritePath = p.getString('sprite') ?? '';
    });
  }

  Future<void> _pickSprite() async {
    final f = await _picker.pickImage(source: ImageSource.gallery);
    if (f == null || !mounted) return;
    final p = await SharedPreferences.getInstance();
    await p.setString('sprite', f.path);
    if (!mounted) return;
    setState(() => _spritePath = f.path);
  }

  void _send() {
    final t = _input.text.trim();
    if (t.isEmpty) return;
    setState(() {
      _msgs.add('$_name：$t');
      _msgs.add('Yumeli：收到，$_name。');
      _input.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final hasImg = _spritePath.isNotEmpty && File(_spritePath).existsSync();
    return Scaffold(
      appBar: AppBar(title: const Text('Yumeli')),
      body: _tab == 0
          ? Column(
              children: [
                Container(
                  height: 160,
                  width: double.infinity,
                  margin: const EdgeInsets.all(12),
                  color: Colors.black12,
                  child: hasImg
                      ? Image.file(File(_spritePath), fit: BoxFit.cover)
                      : Center(child: Text('立绘（$_mood）未绑定')),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: _msgs.length,
                    itemBuilder: (_, i) => ListTile(title: Text(_msgs[i])),
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: TextField(
                          controller: _input,
                          decoration: const InputDecoration(border: OutlineInputBorder()),
                        ),
                      ),
                    ),
                    IconButton(onPressed: _send, icon: const Icon(Icons.send)),
                  ],
                ),
              ],
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                ElevatedButton(onPressed: _pickSprite, child: const Text('选择立绘图片')),
                const SizedBox(height: 12),
                Text('当前立绘路径：$_spritePath'),
                const SizedBox(height: 12),
                Text('已记录条数：${_notes.length}'),
              ],
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.chat), label: '聊天'),
          NavigationDestination(icon: Icon(Icons.settings), label: '立绘'),
        ],
      ),
    );
  }
}
