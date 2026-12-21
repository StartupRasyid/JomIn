import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

class AppError {
  final String userMessage;
  final String? errorRef;

  const AppError({
    required this.userMessage,
    this.errorRef,
  });
}

class AppErrorHandler {
  /// Converts any exception into a short, safe message (never raw stack/code).
  static AppError parse(Object error) {
    if (error is DioException) {
      final data = error.response?.data;
      String? ref;
      if (data is Map && data['errorRef'] is String) {
        ref = data['errorRef'] as String;
      }

      switch (error.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
          return AppError(
            userMessage: 'Connection timed out. Please try again.',
            errorRef: ref,
          );
        case DioExceptionType.connectionError:
          return AppError(
            userMessage: 'Unable to reach server. Check your internet.',
            errorRef: ref,
          );
        default:
          final status = error.response?.statusCode ?? 0;
          if (status == 401) {
            return AppError(
              userMessage: 'Session expired. Please log in again.',
              errorRef: ref,
            );
          }
          if (status == 403) {
            return AppError(
              userMessage: 'You do not have permission for this action.',
              errorRef: ref,
            );
          }
          if (status >= 500) {
            return AppError(
              userMessage: 'Server error. Please try again later.',
              errorRef: ref,
            );
          }
          if (data is Map && data['message'] is String) {
            final msg = (data['message'] as String).trim();
            if (msg.isNotEmpty && msg.length <= 120) {
              return AppError(userMessage: msg, errorRef: ref);
            }
          }
          return AppError(
            userMessage: 'Request failed. Please try again.',
            errorRef: ref,
          );
      }
    }

    return const AppError(
      userMessage: 'Something went wrong. Please try again.',
    );
  }

  /// Shows a short SnackBar with a "Report" action wired to your report system.
  static void showSnackBar(
    BuildContext context,
    Object error, {
    required void Function(AppError appError) onReport,
  }) {
    final appError = parse(error);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          appError.errorRef != null
              ? '${appError.userMessage} (${appError.errorRef})'
              : appError.userMessage,
        ),
        action: SnackBarAction(
          label: 'Report',
          onPressed: () => onReport(appError),
        ),
      ),
    );
  }
}