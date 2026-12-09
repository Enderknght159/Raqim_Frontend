import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:raqim/features/whatsapp/domain/whatsapp_models.dart';

class WhatsAppStore {
  WhatsAppStore._();

  static final WhatsAppStore instance = WhatsAppStore._();

  static const String settingsKey = 'raqim.whatsapp.settings';
  static const String queueKey = 'raqim.whatsapp.queue';
  static const String logKey = 'raqim.whatsapp.log';

  static const int maxLogEntries = 200;

  Future<WhatsAppSettings> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(settingsKey);
    if (raw == null || raw.isEmpty) return WhatsAppSettings.defaults;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return WhatsAppSettings.defaults;
      return WhatsAppSettings.fromJson(Map<String, dynamic>.from(decoded));
    } catch (_) {
      return WhatsAppSettings.defaults;
    }
  }

  Future<void> saveSettings(WhatsAppSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(settingsKey, jsonEncode(settings.toJson()));
  }

  Future<WhatsAppQueueState?> loadQueue() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(queueKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      return WhatsAppQueueState.fromJson(Map<String, dynamic>.from(decoded));
    } catch (_) {
      return null;
    }
  }

  Future<void> saveQueue(WhatsAppQueueState state) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(queueKey, jsonEncode(state.toJson()));
  }

  Future<void> clearQueue() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(queueKey);
  }

  Future<void> appendLog(WhatsAppLogEntry entry) async {
    final current = await loadLog();
    final next = <WhatsAppLogEntry>[entry, ...current];
    if (next.length > maxLogEntries) {
      next.removeRange(maxLogEntries, next.length);
    }
    await _writeLog(next);
  }

  Future<List<WhatsAppLogEntry>> loadLog() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(logKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final entries = <WhatsAppLogEntry>[];
      for (final item in decoded) {
        if (item is! Map) continue;
        try {
          entries.add(
            WhatsAppLogEntry.fromJson(Map<String, dynamic>.from(item)),
          );
        } catch (_) {}
      }
      return entries;
    } catch (_) {
      return const [];
    }
  }

  Future<void> clearLog() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(logKey);
  }

  Future<void> _writeLog(List<WhatsAppLogEntry> entries) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      logKey,
      jsonEncode([for (final entry in entries) entry.toJson()]),
    );
  }
}
