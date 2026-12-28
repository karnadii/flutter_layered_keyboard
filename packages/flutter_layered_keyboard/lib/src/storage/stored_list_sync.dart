import 'dart:async';

import 'package:flutter/foundation.dart';

import 'keyboard_data_store.dart';

/// Loads one list from a [KeyboardDataStore] once, then saves it after every
/// change: one write at a time, the latest state winning.
///
/// Changes made while the load is still running are held back, so the load
/// can merge with them first. The callback given to [start] then returns the
/// merged list to save, or null when there is nothing new to save.
///
/// A store that throws is reported once through [FlutterError.reportError]
/// and never breaks the owner. Disposing stops any write that has not
/// started yet; a write already running may finish.
final class StoredListSync {
  /// Creates a sync for one key in one store, without loading anything yet.
  ///
  /// Call [start] to load, once. Without a store, [ready] is already done
  /// and [save] does nothing.
  StoredListSync({required this._store, required this._key}) {
    if (_store == null) {
      _ready.complete();
    }
  }

  final KeyboardDataStore? _store;
  final String _key;
  final Completer<void> _ready = Completer<void>();

  bool _isDisposed = false;
  bool _isStarted = false;
  bool _isLoading = false;
  bool _isApplyingLoaded = false;
  bool _isWriting = false;
  bool _hasReportedError = false;
  List<String>? _pendingValues;

  /// Completes when loading ended, also after an error or on [dispose].
  Future<void> get ready => _ready.future;

  /// Loads the stored list once and hands it to [onLoaded] with the stored
  /// values, or null when none were there or reading failed.
  ///
  /// [onLoaded] also hears whether [save] was called while loading. It
  /// returns the list to write back after merging, or null to write
  /// nothing. Calling [start] again does nothing.
  void start(
    List<String>? Function(List<String>? loaded, bool hasLocalChanges) onLoaded,
  ) {
    if (_isDisposed || _isStarted || _store == null) return;
    _isStarted = true;
    _isLoading = true;
    unawaited(_load(onLoaded));
  }

  /// Saves [values] as the new stored list.
  ///
  /// While loading, the save waits for the load to merge with it. While a
  /// write is running, only the latest values are written next, so quick
  /// changes coalesce into one more write.
  void save(List<String> values) {
    if (_isDisposed || _store == null || _isApplyingLoaded) return;
    _pendingValues = List<String>.unmodifiable(values);
    if (_isLoading) return;
    _flush();
  }

  /// Stops loading and saving. [ready] completes if it has not yet.
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    _pendingValues = null;
    _completeReady();
  }

  Future<void> _load(
    List<String>? Function(List<String>? loaded, bool hasLocalChanges) onLoaded,
  ) async {
    List<String>? loaded;
    try {
      loaded = await _store!.read(_key);
    } catch (error, stack) {
      _report(error, stack, 'while loading from a KeyboardDataStore');
      loaded = null;
    }
    _isLoading = false;
    if (_isDisposed) return;

    final hasLocalChanges = _pendingValues != null;
    List<String>? merged;
    _isApplyingLoaded = true;
    try {
      merged = onLoaded(loaded, hasLocalChanges);
    } catch (error, stack) {
      _report(error, stack, 'while loading from a KeyboardDataStore');
      merged = null;
    } finally {
      _isApplyingLoaded = false;
    }
    if (_isDisposed) return;

    _pendingValues = merged == null ? null : List<String>.unmodifiable(merged);
    _completeReady();
    _flush();
  }

  void _flush() {
    if (_isDisposed || _isWriting) return;
    final store = _store;
    final pending = _pendingValues;
    if (store == null || pending == null) return;
    _pendingValues = null;
    _isWriting = true;
    unawaited(_write(store, pending));
  }

  Future<void> _write(KeyboardDataStore store, List<String> values) async {
    try {
      await store.write(_key, values);
    } catch (error, stack) {
      _report(error, stack, 'while saving to a KeyboardDataStore');
    } finally {
      _isWriting = false;
      if (_isDisposed) {
        _pendingValues = null;
      } else {
        _flush();
      }
    }
  }

  void _completeReady() {
    if (!_ready.isCompleted) {
      _ready.complete();
    }
  }

  void _report(Object error, StackTrace stack, String action) {
    if (_isDisposed || _hasReportedError) return;
    _hasReportedError = true;
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'flutter_layered_keyboard',
        context: ErrorDescription(action),
      ),
    );
  }
}
