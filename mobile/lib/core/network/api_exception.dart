import 'dart:convert';

import 'package:dio/dio.dart';

class ApiException implements Exception {
  const ApiException({
    this.statusCode,
    required this.code,
    required this.message,
    this.retryAfterSec,
    this.rawData,
  });

  final int? statusCode;
  final String code;
  final String message;
  final int? retryAfterSec;
  final Map<String, dynamic>? rawData;

  bool get isUnauthorized =>
      statusCode == 401 &&
      (code == 'UNAUTHORIZED' ||
          code == 'USER_NOT_FOUND' ||
          code == 'INVALID_TOKEN');

  bool get isInsufficientCauris =>
      statusCode == 402 || code == 'INSUFFICIENT_CAURIS';

  bool get isBouclierBlocked => code == 'BOUCLIER_BABI_BLOCKED';

  bool get isRateLimited =>
      statusCode == 429 ||
      code == 'RATE_LIMITED' ||
      code == 'OTP_COOLDOWN' ||
      code == 'RESET_COOLDOWN';

  factory ApiException.fromResponsePayload({
    required int? statusCode,
    required dynamic payload,
  }) {
    Map<String, dynamic>? map;
    if (payload is Map<String, dynamic>) {
      map = payload;
    } else if (payload is Map) {
      map = payload.map(
        (key, value) => MapEntry(key.toString(), value),
      );
    } else if (payload is String && payload.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(payload);
        if (decoded is Map<String, dynamic>) {
          map = decoded;
        }
      } catch (_) {
        // Ignore non-JSON error body
      }
    }

    if (map != null) {
      final errorObj = map['error'];
      if (errorObj is Map) {
        final err = errorObj.map(
          (key, value) => MapEntry(key.toString(), value),
        );
        return ApiException(
          statusCode: statusCode,
          code: err['code']?.toString() ?? 'API_ERROR',
          message: err['message']?.toString() ??
              'Erreur serveur (${statusCode ?? 'inconnue'})',
          retryAfterSec: (err['retryAfterSec'] as num?)?.toInt(),
          rawData: err,
        );
      }

      // Exception E8: e.g. HTTP 400 on /wallet/daily-checkin returns
      // {success: false, data: {ok: false, alreadyClaimed: true, message: ...}}
      final dataObj = map['data'];
      if (dataObj is Map) {
        final data = dataObj.map(
          (key, value) => MapEntry(key.toString(), value),
        );
        final alreadyClaimed = data['alreadyClaimed'] == true;
        return ApiException(
          statusCode: statusCode,
          code: alreadyClaimed
              ? 'ALREADY_CLAIMED'
              : (data['code']?.toString() ?? 'API_ERROR'),
          message: data['message']?.toString() ??
              'Erreur serveur (${statusCode ?? 'inconnue'})',
          retryAfterSec: (data['retryAfterSec'] as num?)?.toInt(),
          rawData: data,
        );
      }

      if (map['message'] != null) {
        return ApiException(
          statusCode: statusCode,
          code: map['code']?.toString() ?? 'API_ERROR',
          message: map['message'].toString(),
          retryAfterSec: (map['retryAfterSec'] as num?)?.toInt(),
          rawData: map,
        );
      }
    }

    return ApiException(
      statusCode: statusCode,
      code: 'NETWORK_ERROR',
      message: statusCode != null
          ? 'Erreur réseau ($statusCode)'
          : 'Erreur réseau inconnue',
    );
  }

  factory ApiException.fromDioException(DioException e) {
    if (e.response != null) {
      return ApiException.fromResponsePayload(
        statusCode: e.response?.statusCode,
        payload: e.response?.data,
      );
    }

    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.transformTimeout:
        return const ApiException(
          code: 'TIMEOUT',
          message:
              'Le serveur met du temps à répondre (démarrage en cours). Veuillez réessayer.',
        );
      case DioExceptionType.connectionError:
        return const ApiException(
          code: 'CONNECTION_ERROR',
          message:
              'Impossible de joindre le serveur AKWABA. Vérifiez votre connexion internet.',
        );
      case DioExceptionType.cancel:
        return const ApiException(
          code: 'CANCELLED',
          message: 'Requête annulée.',
        );
      case DioExceptionType.badCertificate:
      case DioExceptionType.badResponse:
      case DioExceptionType.unknown:
        return ApiException(
          code: 'NETWORK_ERROR',
          message: e.message ?? 'Erreur réseau inattendue.',
        );
    }
  }

  @override
  String toString() => 'ApiException($statusCode, $code: $message)';
}
