import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SecureStorageService {
  // ─── ключи ───────────────────────────────────────────────────────────────
  static const _kAccess   = 'accessToken';
  static const _kRefresh  = 'refreshToken';
  static const _kUserId   = 'userIdStorage';
  static const _kVerified = 'userIsVerifyStorage';

  // ─── режим работы ────────────────────────────────────────────────────────
  /// В debug-режиме Keychain/Keystore сразу считаем «отключённым»,
  /// чтобы на эмуляторе не получать -34018.
  static bool _keychainBroken = kDebugMode;

  /// Создаём secure-хранилище только если оно реально понадобится.
  static final FlutterSecureStorage? _secure =
      _keychainBroken ? null : const FlutterSecureStorage();

  // ─── RAM-кэш (быстро, синхронно) ─────────────────────────────────────────
  static String? _ramAccess, _ramRefresh;
  static String? _ramUserId, _ramVerified;      // 👈 добавили

  // ═══════════════ TOKENS ═════════════════════════════════════════════════
  Future<void> writeTokens(String access, String refresh) async {
    if (_keychainBroken) return _saveToBackup(access, refresh);

    try {
      await _secure!.write(key: _kAccess,  value: access);
      await _secure!.write(key: _kRefresh, value: refresh);
    } on PlatformException catch (e) {
      if (_isKeychainErr(e)) {
        _disableKeychain();
        await _saveToBackup(access, refresh);
      } else {
        rethrow;
      }
    }
  }

  Future<String?> getAccessToken()  => _read(_kAccess,  ram: _ramAccess);
  Future<String?> getRefreshToken() => _read(_kRefresh, ram: _ramRefresh);

  // ═══════════════ USER DATA ══════════════════════════════════════════════
  Future<void> setUserId(String id)        => _write(_kUserId,   id);
  Future<void> setUserVerified(bool value) => _write(_kVerified, value.toString());

  Future<String?> getUserId()        => _read(_kUserId,  ram: _ramUserId);
  Future<bool>    isUserVerified() async =>
      (await _read<String>(_kVerified, ram: _ramVerified)) == 'true';

  // ═══════════════ DELETE ALL ═════════════════════════════════════════════
  Future<void> deleteAll() async {
    if (!_keychainBroken) {
      try {
        await _secure!.delete(key: _kAccess);
        await _secure!.delete(key: _kRefresh);
        await _secure!.delete(key: _kUserId);
        await _secure!.delete(key: _kVerified);
      } on PlatformException catch (e) {
        if (!_isKeychainErr(e)) rethrow;
        _disableKeychain();
      }
    }

    // чистим fallback ─ RAM + SharedPreferences
    _ramAccess = _ramRefresh = null;
    _ramUserId = _ramVerified = null;            // 👈 чистим новый кэш

    final sp = await SharedPreferences.getInstance();
    await sp.remove(_kAccess);
    await sp.remove(_kRefresh);
    await sp.remove(_kUserId);
    await sp.remove(_kVerified);
  }

  // ═══════════════ PRIVATE ════════════════════════════════════════════════
  Future<T?> _read<T>(String key, {T? ram}) async {
    if (_keychainBroken) return _readFromBackup<T>(key, ram);

    try {
      return (await _secure!.read(key: key) as T?) ?? ram;
    } on PlatformException catch (e) {
      if (_isKeychainErr(e)) {
        _disableKeychain();
        return _readFromBackup<T>(key, ram);
      }
      rethrow;
    }
  }

  Future<void> _write(String key, String value) async {
    // --- обновляем RAM-кэш мгновенно ---
    switch (key) {
      case _kUserId:   _ramUserId   = value; break;
      case _kVerified: _ramVerified = value; break;
    }

    if (_keychainBroken) {
      final sp = await SharedPreferences.getInstance();
      await sp.setString(key, value);
      return;
    }

    try {
      await _secure!.write(key: key, value: value);
    } on PlatformException catch (e) {
      if (_isKeychainErr(e)) {
        _disableKeychain();
        final sp = await SharedPreferences.getInstance();
        await sp.setString(key, value);
      } else {
        rethrow;
      }
    }
  }

  // ── fallback helpers ────────────────────────────────────────────────────
  Future<void> _saveToBackup(String access, String refresh) async {
    _ramAccess  = access;
    _ramRefresh = refresh;
    final sp = await SharedPreferences.getInstance();
    await sp.setString(_kAccess,  access);
    await sp.setString(_kRefresh, refresh);
  }

  Future<T?> _readFromBackup<T>(String key, T? ram) async {
    // сперва пробуем RAM-кэш (самый быстрый путь)
    switch (key) {
      case _kUserId:
        if (_ramUserId != null)   return _ramUserId as T;
        break;
      case _kVerified:
        if (_ramVerified != null) return _ramVerified as T;
        break;
    }

    final sp = await SharedPreferences.getInstance();
    return (sp.getString(key) as T?) ?? ram;
  }

  bool _isKeychainErr(PlatformException e) =>
      e.code == 'Unexpected security result code' ||
      (e.message?.contains('-34018') ?? false);

  void _disableKeychain() {
    debugPrint('⚠️  Keychain unavailable — switch to SharedPreferences');
    _keychainBroken = true;
  }
}
