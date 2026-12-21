import 'dart:async';
import 'dart:js_interop';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web/web.dart' as web;

import '../data/session.dart';

/// Conexión real del navegador (online/offline).
final onlineProvider = StreamProvider<bool>((ref) {
  final ctrl = StreamController<bool>();
  ctrl.add(web.window.navigator.onLine);
  final on = ((web.Event _) => ctrl.add(true)).toJS;
  final off = ((web.Event _) => ctrl.add(false)).toJS;
  web.window.addEventListener('online', on);
  web.window.addEventListener('offline', off);
  ref.onDispose(() {
    web.window.removeEventListener('online', on);
    web.window.removeEventListener('offline', off);
    ctrl.close();
  });
  return ctrl.stream;
});

/// ¿Hay escrituras locales aún sin confirmar por el servidor? (Firestore offline)
final pendingWritesProvider = StreamProvider<bool>((ref) {
  final bizId = ref.watch(currentBizIdProvider);
  if (bizId == null) return Stream.value(false);
  return bizRef(bizId)
      .collection('appointments')
      .orderBy('createdAt', descending: true)
      .limit(5)
      .snapshots(includeMetadataChanges: true)
      .map((q) => q.metadata.hasPendingWrites);
});
