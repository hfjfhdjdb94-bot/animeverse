import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'store.dart';

void go(BuildContext c, Widget w) => Navigator.push(c, MaterialPageRoute(builder: (_) => w));
void toast(BuildContext c, String m) => ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m)));

Future<List<String>?> ask(BuildContext context, String title, List<String> labels, [List<String>? init]) {
  final f = [for (var i = 0; i < labels.length; i++) TextEditingController(text: init?[i])];
  return showDialog<List<String>>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < labels.length; i++)
            TextField(controller: f[i], maxLength: i == 0 ? 200 : 500, minLines: 1, maxLines: 4, decoration: InputDecoration(labelText: labels[i])),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('ยกเลิก')),
        FilledButton(
          onPressed: () {
            if (f[0].text.trim().isNotEmpty) Navigator.pop(c, [for (final x in f) x.text.trim()]);
          },
          child: const Text('บันทึก')),
      ],
    ),
  );
}

class Page extends StatelessWidget {
  final String title, empty;
  final List<Widget> Function(BuildContext) items;
  final void Function(BuildContext)? add;
  const Page(this.title, this.items, {super.key, this.add, this.empty = 'ยังไม่มีข้อมูล กด + เพื่อสร้าง'});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (c, _) {
          final list = items(c);
          return Scaffold(
            appBar: AppBar(title: Text(title)),
            body: list.isEmpty ? Center(child: Text(empty)) : ListView(children: list),
            floatingActionButton: add == null ? null : FloatingActionButton(onPressed: () => add!(c), child: const Icon(Icons.add)),
          );
        });
}

const charFields = ['ชื่อ', 'อายุ', 'บุคลิกและน้ำเสียง', 'ประวัติ เผ่าพันธุ์ พลัง จุดอ่อน'];
Future<void> createChar(BuildContext c) async {
  final v = await ask(c, 'สร้างตัวละคร', charFields);
  if (v != null) store.addChar(v);
}

Widget library() => Page('คลังตัวละคร', add: createChar, (c) => [
      for (final ch in store.chars)
        ListTile(
          leading: CircleAvatar(child: Text((ch['name'] as String).characters.first)),
          title: Text(ch['name']),
          subtitle: Text(ch['personality']),
          onTap: () => go(c, ChatScreen(ch)),
          trailing: PopupMenuButton<String>(
            onSelected: (a) async {
              if (a == 'del') return store.removeChar(ch);
              if (a == 'edit') {
                const keys = ['name', 'age', 'personality', 'background'];
                final v = await ask(c, 'แก้ไขตัวละคร', charFields, [for (final k in keys) ch[k]]);
                if (v == null) return;
                for (var i = 0; i < 4; i++) {
                  ch[keys[i]] = v[i];
                }
              } else {
                ch['world'] = a;
              }
              store.save();
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'edit', child: Text('แก้ไข')),
              for (final w in store.worlds) PopupMenuItem(value: w['id'], child: Text('ย้ายไป ${w['name']}')),
              const PopupMenuItem(value: 'del', child: Text('ลบ')),
            ],
          ),
        )
    ]);

void addWorld(String name, String desc) {
  store.worlds.add({'id': newId(), 'name': name, 'desc': desc});
  store.save();
}

Widget worldPage() => Page('สร้างโลก', add: (c) async {
      final v = await ask(c, 'โลกใหม่', ['ชื่อโลก', 'กฎ ระบบพลัง สถานที่ ประวัติศาสตร์']);
      if (v != null) addWorld(v[0], v[1]);
    }, (c) => [for (final w in store.worlds) ListTile(title: Text(w['name']), subtitle: Text(w['desc']))]);

const presets = {
  'แฟนตาซี': 'อาณาจักรดาบและเวทมนตร์', 'เทพเซียน': 'สำนักบำเพ็ญเพียรบนยอดเขา',
  'โรงเรียนเวทมนตร์': 'โรงเรียนที่นักเรียนฝึกธาตุประจำตัว', 'ไซไฟ': 'อาณานิคมอวกาศ', 'ต่างโลก': 'ผู้มาเยือนจากโลกอื่น',
};
Widget explore() => Page('สำรวจโลก', (c) => [
      for (final e in presets.entries)
        ListTile(
          title: Text(e.key),
          subtitle: Text(e.value),
          trailing: FilledButton(
            onPressed: () {
              addWorld(e.key, e.value);
              toast(c, 'เพิ่มโลก ${e.key} แล้ว');
            },
            child: const Text('เพิ่ม')),
        )
    ]);

Widget memoryPage() => Page('คลังความทรงจำ', empty: 'พิมพ์ "จำไว้ ..." ในแชตเพื่อบันทึก', (c) => [
      SwitchListTile(
        title: const Text('บันทึกความทรงจำใหม่'),
        value: store.d['remember'],
        onChanged: (v) {
          store.d['remember'] = v;
          store.save();
        }),
      for (final m in store.memories)
        ListTile(
          title: Text(m['text']),
          onTap: () async {
            final v = await ask(c, 'แก้ความทรงจำ', ['ข้อความ'], [m['text']]);
            if (v == null) return;
            m['text'] = v[0];
            store.save();
          },
          trailing: IconButton(
            tooltip: 'ลบ',
            icon: const Icon(Icons.delete_outline),
            onPressed: () {
              store.memories.remove(m);
              store.save();
            }),
        )
    ]);

Widget relations() => Page('ความสัมพันธ์', empty: 'ยังไม่มีตัวละคร', (c) => [
      for (final ch in store.chars)
        ExpansionTile(
          title: Text(ch['name']),
          subtitle: Text(level(ch['stats']['intimacy'])),
          children: [
            for (final s in statNames.entries)
              ListTile(dense: true, title: Text('${s.value} ${ch['stats'][s.key]}'), subtitle: LinearProgressIndicator(value: ch['stats'][s.key] / 100)),
            for (final h in ch['history']) ListTile(dense: true, title: Text(h)),
          ],
        )
    ]);

Widget chatList() => Page('แชตกับ AI', empty: 'สร้างตัวละครก่อนเริ่มแชต', (c) => [
      for (final ch in store.chars) ListTile(title: Text(ch['name']), onTap: () => go(c, ChatScreen(ch)))
    ]);

class ChatScreen extends StatefulWidget {
  final Map ch;
  const ChatScreen(this.ch, {super.key});
  @override
  State<ChatScreen> createState() => _ChatState();
}

class _ChatState extends State<ChatScreen> {
  final input = TextEditingController();
  bool busy = false;

  Future<void> send() async {
    final t = input.text.trim();
    if (t.isEmpty || busy) return;
    setState(() => busy = true);
    input.clear();
    try {
      await store.send(widget.ch, t);
    } catch (e) {
      input.text = t;
      if (mounted) toast(context, 'ส่งไม่สำเร็จ ตรวจอินเทอร์เน็ตแล้วลองใหม่ ($e)');
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final log = store.chat(widget.ch['id']).reversed.toList();
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text('${widget.ch['name']} (${signedIn ? 'AI' : 'Demo'})')),
      body: SafeArea(
        child: Column(children: [
          if (busy) const LinearProgressIndicator(),
          Expanded(
            child: ListView(reverse: true, children: [
              for (final m in log)
                Align(
                  alignment: m['me'] ? Alignment.centerRight : Alignment.centerLeft,
                  child: Card(
                    color: m['me'] ? cs.primaryContainer : null,
                    child: Padding(padding: const EdgeInsets.all(12), child: Text(m['text'])),
                  ),
                )
            ]),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Row(children: [
              Expanded(child: TextField(controller: input, maxLength: 1000, decoration: const InputDecoration(hintText: 'พิมพ์ข้อความ', counterText: ''))),
              IconButton(tooltip: 'ส่ง', onPressed: busy ? null : send, icon: const Icon(Icons.send)),
            ]),
          ),
        ]),
      ),
    );
  }
}

class Settings extends StatefulWidget {
  const Settings({super.key});
  @override
  State<Settings> createState() => _SettingsState();
}

class _SettingsState extends State<Settings> {
  final email = TextEditingController(), pass = TextEditingController();
  bool busy = false;

  Future<void> run(Future Function(GoTrueClient) f) async {
    setState(() => busy = true);
    try {
      await f(Supabase.instance.client.auth);
      if (mounted) toast(context, signedIn ? 'เข้าสู่ระบบแล้ว' : 'ยังไม่ได้เข้าสู่ระบบ (ถ้าเพิ่งสมัคร ให้ยืนยันอีเมล)');
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('ตั้งค่า')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          const Text('ข้อมูลตัวละคร โลก และแชตเก็บในเครื่องนี้ ยังไม่ซิงก์ขึ้น Cloud'),
          if (!cloud) const Text('โหมด Demo: ยังไม่ได้ตั้งค่า Supabase ตอน build')
          else if (signedIn) FilledButton(onPressed: busy ? null : () => run((a) => a.signOut()), child: const Text('ออกจากระบบ'))
          else ...[
            TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'อีเมล')),
            TextField(controller: pass, obscureText: true, decoration: const InputDecoration(labelText: 'รหัสผ่าน')),
            FilledButton(onPressed: busy ? null : () => run((a) => a.signInWithPassword(email: email.text.trim(), password: pass.text)), child: const Text('เข้าสู่ระบบ')),
            TextButton(onPressed: busy ? null : () => run((a) => a.signUp(email: email.text.trim(), password: pass.text)), child: const Text('สมัครสมาชิก')),
          ],
        ]),
      );
}

class Home extends StatelessWidget {
  const Home({super.key});
  @override
  Widget build(BuildContext context) {
    ListTile item(IconData i, String t, VoidCallback? f) => ListTile(leading: Icon(i), title: Text(t), enabled: f != null, subtitle: f == null ? const Text('ยังไม่ได้สร้าง') : null, onTap: f);
    return Scaffold(
      appBar: AppBar(title: const Text('AnimeVerse AI')),
      body: ListView(children: [
        ListenableBuilder(listenable: store, builder: (_, __) => Padding(padding: const EdgeInsets.all(16), child: Text('ตัวละคร ${store.chars.length}  โลก ${store.worlds.length}', style: Theme.of(context).textTheme.headlineSmall))),
        item(Icons.public, 'สำรวจโลก', () => go(context, explore())),
        item(Icons.people, 'คลังตัวละคร', () => go(context, library())),
        item(Icons.person_add, 'สร้างตัวละคร', () => createChar(context)),
        item(Icons.map, 'สร้างโลก', () => go(context, worldPage())),
        item(Icons.chat, 'แชตกับ AI', () => go(context, chatList())),
        item(Icons.call, 'โทรด้วยเสียง', null),
        item(Icons.auto_stories, 'ภารกิจและเนื้อเรื่อง', null),
        item(Icons.psychology, 'คลังความทรงจำ', () => go(context, memoryPage())),
        item(Icons.favorite, 'สถานะความสัมพันธ์', () => go(context, relations())),
        item(Icons.settings, 'ตั้งค่า', () => go(context, const Settings())),
      ]),
    );
  }
}
