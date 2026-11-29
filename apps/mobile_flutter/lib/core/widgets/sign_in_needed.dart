import 'dart:async';

import 'package:event_tree/core/network/api_error.dart';
import 'package:event_tree/core/router/app_router.dart';
import 'package:event_tree/data/providers/saved_providers.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Runs a Save or Follow and says how it went.
///
/// [action] returns the message to show. Signed out, it offers to log
/// in and come back to [from]; a failed request says so instead of
/// failing quietly.
Future<void> runLibraryAction(
  BuildContext context, {
  required String from,
  required Future<String> Function() action,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final router = GoRouter.of(context);
  String message;
  SnackBarAction? next;
  try {
    message = await action();
  } on SignInRequired {
    message = 'Log in to save events and follow hosts. Only you see them.';
    next = SnackBarAction(
      label: 'Log in',
      onPressed: () => unawaited(router.push(AppRoutes.signInFrom(from))),
    );
  } on ApiError catch (error) {
    message = error.message;
  }
  messenger
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(message), action: next));
}
