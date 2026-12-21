import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class SavedGroup {
  final String id;
  String title;
  List<String> names;
  SavedGroup({required this.id, required this.title, required this.names});

  Map<String, dynamic> toJson() => {'id': id, 'title': title, 'names': names};
  factory SavedGroup.fromJson(Map<String, dynamic> j) => SavedGroup(
        id: j['id'] as String,
        title: j['title'] as String,
        names: (j['names'] as List).cast<String>(),
      );
}

/// Listas de personas guardadas en el propio móvil.
class GroupsStore {
  static const _key = 'saved_groups_v1';

  static Future<List<SavedGroup>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return [];
    return (jsonDecode(raw) as List)
        .map((e) => SavedGroup.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  static Future<void> saveAll(List<SavedGroup> groups) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(groups.map((g) => g.toJson()).toList()));
  }

  static Future<void> upsert(SavedGroup g) async {
    final all = await load();
    final i = all.indexWhere((x) => x.id == g.id);
    if (i >= 0) {
      all[i] = g;
    } else {
      all.add(g);
    }
    await saveAll(all);
  }

  static Future<void> remove(String id) async {
    final all = await load()..removeWhere((g) => g.id == id);
    await saveAll(all);
  }
}
