import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class AppRepository {
  static const _user = 'cs_user', _reports = 'cs_reports', _favorites = 'cs_favorites';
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

  Future<void> addReport(Map<String, dynamic> r) async {
    final p = await SharedPreferences.getInstance();
    final a = await reports();
    a.insert(0, r);
    await p.setString(_reports, jsonEncode(a));
  }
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
