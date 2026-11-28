import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class AppRepository {
  static const _user = 'cs_user';
  static const _reports = 'cs_reports';
  static const _favorites = 'cs_favorites';

  Future<void> saveUser(String name, String email) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_user, jsonEncode({'name': name, 'email': email}));
  }

  Future<Map<String, dynamic>?> user() async {
    final s = (await SharedPreferences.getInstance()).getString(_user);
    return s == null ? null : Map<String, dynamic>.from(jsonDecode(s));
  }

  Future<void> signOut() async {
    final p = await SharedPreferences.getInstance();
    await p.remove(_user);
  }

  Future<List<Map<String, dynamic>>> reports() async {
    final s = (await SharedPreferences.getInstance()).getString(_reports);
    return s == null
        ? []
        : (jsonDecode(s) as List)
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
  }

  Future<void> addReport(Map<String, dynamic> report) async {
    final p = await SharedPreferences.getInstance();
    final items = await reports();
    items.insert(0, report);
    await p.setString(_reports, jsonEncode(items));
  }

  Future<List<String>> favorites() async {
    final p = await SharedPreferences.getInstance();
    return p.getStringList(_favorites) ?? <String>[];
  }

  Future<bool> toggleFavorite(String stationId) async {
    final p = await SharedPreferences.getInstance();
    final saved = p.getStringList(_favorites) ?? <String>[];
    final isSaved = saved.contains(stationId);
    if (isSaved) {
      saved.remove(stationId);
    } else {
      saved.add(stationId);
    }
    await p.setStringList(_favorites, saved);
    return !isSaved;
  }
}
