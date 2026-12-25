import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const supaUrl = String.fromEnvironment('SUPABASE_URL');
const supaKey = String.fromEnvironment('SUPABASE_ANON_KEY');
const cloud = supaUrl != '' && supaKey != '';
bool get signedIn => cloud && Supabase.instance.client.auth.currentUser != null;

const statNames = {
  'intimacy': 'ความสนิท', 'trust': 'ความไว้วางใจ', 'respect': 'ความเคารพ',
  'happiness': 'ความสุข', 'anger': 'ความโกรธ', 'fear': 'ความกลัว',
  'impression': 'ความประทับใจ',
};
String level(int v) => const ['คนแปลกหน้า', 'คนรู้จัก', 'เริ่มสนิท', 'เพื่อน', 'เพื่อนสนิท', 'คนสำคัญ'][(v ~/ 17).clamp(0, 5)];
String newId() => DateTime.now().microsecondsSinceEpoch.toString();

class Store extends ChangeNotifier {
  Map<String, dynamic> d = {'chars': [], 'worlds': [], 'memories': [], 'chats': {}, 'remember': true};
  late SharedPreferences _p;
  List get chars => d['chars'];
  List get worlds => d['worlds'];
  List get memories => d['memories'];
  List chat(String id) => (d['chats'] as Map).putIfAbsent(id, () => []);

  Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    final s = _p.getString('data');
    if (s != null) d = jsonDecode(s);
  }

  Future<void> save() async {
    notifyListeners();
    await _p.setString('data', jsonEncode(d));
  }

  void addChar(List<String> v) {
    chars.add({
      'id': newId(), 'name': v[0], 'age': v[1], 'personality': v[2], 'background': v[3],
      'world': null, 'history': [],
      'stats': {for (final k in statNames.keys) k: k == 'happiness' ? 50 : 0},
    });
    save();
  }

  void removeChar(Map c) {
    chars.remove(c);
    (d['chats'] as Map).remove(c['id']);
    memories.removeWhere((m) => m['char'] == c['id']);
    save();
  }

  void _apply(Map c, Map deltas, String reason) {
    if (reason.isEmpty) return;
    deltas.forEach((k, v) {
      if (!statNames.containsKey(k) || v is! num || v == 0) return;
      final old = c['stats'][k] as int;
      final now = (old + v.toInt().clamp(-5, 5)).clamp(0, 100);
      if (now == old) return;
      c['stats'][k] = now;
      c['history'].insert(0, '${statNames[k]} $old → $now: $reason');
    });
  }

  Future<void> send(Map c, String text) async {
    final log = chat(c['id']);
    final past = log.length > 12 ? log.sublist(log.length - 12) : [...log];
    final mine = {'me': true, 'text': text};
    log.add(mine);
    await save();
    try {
      Map r;
      if (signedIn) {
        final world = worlds.where((w) => w['id'] == c['world']).firstOrNull;
        final mem = memories.where((m) => m['char'] == c['id']).map((m) => m['text']).toList();
        final res = await Supabase.instance.client.functions.invoke('chat', body: {
          'character': {for (final k in ['name', 'age', 'personality', 'background', 'stats']) k: c[k]},
          'world': world?['desc'],
          'memories': mem.length > 10 ? mem.sublist(mem.length - 10) : mem,
          'history': past,
          'message': text,
        });
        r = res.data;
      } else {
        r = _demo(c, text);
      }
      log.add({'me': false, 'text': r['reply']});
      _apply(c, r['deltas'] ?? {}, r['reason'] ?? '');
      if (d['remember'] && text.startsWith('จำไว้')) {
        memories.add({'id': newId(), 'char': c['id'], 'text': text.substring(5).trim()});
      }
      await save();
    } catch (e) {
      log.remove(mine);
      await save();
      rethrow;
    }
  }

  // Demo Mode: กฎคำสำคัญง่าย ๆ ไม่ใช่ AI
  Map _demo(Map c, String t) {
    if (t.contains('ขอบคุณ')) {
      return {'reply': '[Demo] ${c['name']}: ยินดีนะ', 'deltas': {'trust': 1}, 'reason': 'ผู้เล่นกล่าวขอบคุณ'};
    }
    if (t.contains('โง่') || t.contains('เกลียด')) {
      return {'reply': '[Demo] ${c['name']}: พูดแบบนี้เราไม่ชอบ', 'deltas': {'anger': 3}, 'reason': 'ผู้เล่นใช้คำพูดรุนแรง'};
    }
    return {'reply': '[Demo] ${c['name']} ได้รับข้อความแล้ว (ล็อกอินเพื่อคุยกับ AI จริง)'};
  }
}

final store = Store();
