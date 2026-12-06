import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/ws/realtime_socket.dart';
import '../../auth/application/auth_controller.dart';
import '../data/safety_image_validator.dart';
import '../data/safety_models.dart';
import '../data/safety_repository.dart';

abstract interface class ImagePickerPort {
  Future<Uint8List?> pickImageBytes({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
  });
}

class ImagePickerAdapter implements ImagePickerPort {
  ImagePickerAdapter({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<Uint8List?> pickImageBytes({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
  }) async {
    final file = await _picker.pickImage(
      source: source,
      maxWidth: maxWidth,
      maxHeight: maxHeight,
      imageQuality: imageQuality,
      preferredCameraDevice: preferredCameraDevice,
    );
    if (file == null) {
      return null;
    }
    return file.readAsBytes();
  }
}

final imagePickerPortProvider = Provider<ImagePickerPort>((ref) {
  return ImagePickerAdapter();
});

class SafetyState {
  const SafetyState({
    this.isLoadingChallenge = false,
    this.isSubmitting = false,
    this.isReportingOrBlocking = false,
    this.challengeResponse,
    this.pendingImageBytes,
    this.pendingImageDataUri,
    this.lastSubmitResponse,
    this.wsNotification,
    this.infoMessage,
    this.errorMessage,
  });

  final bool isLoadingChallenge;
  final bool isSubmitting;
  final bool isReportingOrBlocking;
  final SafetyChallengeResponse? challengeResponse;
  final Uint8List? pendingImageBytes;
  final String? pendingImageDataUri;
  final SelfieVerifyResponse? lastSubmitResponse;
  final String? wsNotification;
  final String? infoMessage;
  final String? errorMessage;

  SafetyState copyWith({
    bool? isLoadingChallenge,
    bool? isSubmitting,
    bool? isReportingOrBlocking,
    SafetyChallengeResponse? challengeResponse,
    Uint8List? pendingImageBytes,
    String? pendingImageDataUri,
    bool clearPendingImage = false,
    SelfieVerifyResponse? lastSubmitResponse,
    String? wsNotification,
    bool clearWsNotification = false,
    String? infoMessage,
    bool clearInfo = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return SafetyState(
      isLoadingChallenge: isLoadingChallenge ?? this.isLoadingChallenge,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      isReportingOrBlocking:
          isReportingOrBlocking ?? this.isReportingOrBlocking,
      challengeResponse: challengeResponse ?? this.challengeResponse,
      pendingImageBytes: clearPendingImage
          ? null
          : (pendingImageBytes ?? this.pendingImageBytes),
      pendingImageDataUri: clearPendingImage
          ? null
          : (pendingImageDataUri ?? this.pendingImageDataUri),
      lastSubmitResponse: lastSubmitResponse ?? this.lastSubmitResponse,
      wsNotification:
          clearWsNotification ? null : (wsNotification ?? this.wsNotification),
      infoMessage: clearInfo ? null : (infoMessage ?? this.infoMessage),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class SafetyController extends Notifier<SafetyState> {
  static const int minSelfieBytes = 32;
  static const int maxSelfieBytes = 3 * 1024 * 1024;

  StreamSubscription<WsEvent>? _wsSub;

  SafetyRepository get _repo => ref.read(safetyRepositoryProvider);
  ImagePickerPort get _picker => ref.read(imagePickerPortProvider);

  @override
  SafetyState build() {
    _wsSub?.cancel();
    _wsSub = ref.read(realtimeSocketProvider).events.listen(_handleWsEvent);
    ref.onDispose(() {
      _wsSub?.cancel();
    });
    return const SafetyState();
  }

  void _handleWsEvent(WsEvent event) {
    if (event is! WsVerificationUpdated || !ref.mounted) {
      return;
    }
    final isVerified = event.status == 'verified';
    final notice = isVerified
        ? 'Bouclier Babi : badge Vérifié 225 activé ! Score : ${event.trustScore}/100'
        : 'Bouclier Babi : selfie refusé${event.note != null && event.note!.isNotEmpty ? ' (${event.note})' : ''}. Vous pouvez réessayer.';

    final existingChallenge = state.challengeResponse;
    SafetyChallengeResponse? updatedChallenge;
    if (existingChallenge != null) {
      final prevLatest = existingChallenge.latestVerification;
      final updatedLatest = VerificationSubmission(
        id: event.verificationId.isNotEmpty
            ? event.verificationId
            : (prevLatest?.id ?? ''),
        challengeCode: prevLatest?.challengeCode ??
            existingChallenge.challenge.code,
        challengeLabel: prevLatest?.challengeLabel ??
            existingChallenge.challenge.label,
        status: event.status,
        aiProvider: prevLatest?.aiProvider ?? 'manual_queue',
        aiConfidence: prevLatest?.aiConfidence ?? 0.0,
        aiReason: prevLatest?.aiReason ?? '',
        reviewerNote: event.note ?? '',
        reviewedAt: DateTime.now().toUtc().toIso8601String(),
        createdAt: prevLatest?.createdAt ?? '',
      );
      updatedChallenge = existingChallenge.copyWith(
        verified225: event.verified225,
        trustScore: event.trustScore,
        latestVerification: updatedLatest,
      );
    }

    state = state.copyWith(
      challengeResponse: updatedChallenge,
      wsNotification: notice,
      infoMessage: notice,
      clearError: true,
    );

    final currentUser = ref.read(authControllerProvider).user;
    if (currentUser != null) {
      ref.read(authControllerProvider.notifier).updateUser(
            currentUser.copyWith(
              verified225: event.verified225,
              trustScore: event.trustScore,
            ),
          );
    }
    unawaited(
      ref.read(authControllerProvider.notifier).refreshMe().catchError((_) {}),
    );
  }

  Future<void> loadChallenge({bool silent = false}) async {
    state = state.copyWith(
      isLoadingChallenge: true,
      clearError: !silent,
    );
    try {
      final response = await _repo.fetchChallenge();
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        isLoadingChallenge: false,
        challengeResponse: response,
        clearError: true,
      );
    } on ApiException catch (e) {
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        isLoadingChallenge: false,
        errorMessage: silent ? null : e.message,
      );
    } catch (_) {
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        isLoadingChallenge: false,
        errorMessage:
            silent ? null : 'Impossible de charger le défi Bouclier Babi.',
      );
    }
  }

  Future<bool> pickSelfie({required ImageSource source}) async {
    try {
      final bytes = await _picker.pickImageBytes(
        source: source,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 85,
        preferredCameraDevice: CameraDevice.front,
      );
      if (!ref.mounted || bytes == null) {
        return false;
      }
      return setSelfieBytes(bytes);
    } catch (_) {
      if (!ref.mounted) {
        return false;
      }
      state = state.copyWith(
        errorMessage:
            'Impossible d’accéder à la caméra ou à la galerie photo.',
      );
      return false;
    }
  }

  bool setSelfieBytes(Uint8List bytes) {
    try {
      final validated = validateAndEncodeImage(
        bytes,
        minBytes: minSelfieBytes,
        maxBytes: maxSelfieBytes,
        tooSmallMessage: 'Fichier image selfie trop petit ou corrompu.',
        tooLargeMessage: 'Image selfie trop volumineuse (max 3 Mo).',
        invalidFormatMessage:
            'Format selfie invalide (JPEG, PNG ou WebP uniquement).',
      );
      state = state.copyWith(
        pendingImageBytes: validated.bytes,
        pendingImageDataUri: validated.dataUri,
        clearError: true,
        clearInfo: true,
      );
      return true;
    } on ImageValidationException catch (e) {
      state = state.copyWith(errorMessage: e.message);
      return false;
    }
  }

  void clearPendingSelfie() {
    state = state.copyWith(clearPendingImage: true, clearError: true);
  }

  void clearMessages() {
    state = state.copyWith(
      clearError: true,
      clearInfo: true,
      clearWsNotification: true,
    );
  }

  Future<SelfieVerifyResponse?> submitSelfie() async {
    final imageBase64 = state.pendingImageDataUri;
    if (imageBase64 == null || imageBase64.isEmpty) {
      state = state.copyWith(
        errorMessage: 'Prenez ou importez d’abord un selfie du défi du jour.',
      );
      return null;
    }

    final challengeCode =
        state.challengeResponse?.challenge.code ?? 'VICTORY_CHIN';

    state = state.copyWith(
      isSubmitting: true,
      clearError: true,
      clearInfo: true,
    );

    try {
      final response = await _repo.submitSelfie(
        challengeCode: challengeCode,
        imageBase64: imageBase64,
      );
      if (!ref.mounted) {
        return null;
      }

      if (response.user != null) {
        ref.read(authControllerProvider.notifier).updateUser(response.user!);
      }

      final String message;
      if (response.status == 'verified') {
        message =
            'Selfie validé ! Badge Vérifié 225 activé (${response.trustScore}/100).';
      } else if (response.status == 'rejected') {
        message = response.aiReason.isNotEmpty
            ? response.aiReason
            : 'Selfie refusé — nouvel essai requis.';
      } else {
        message = response.aiReason.isNotEmpty
            ? response.aiReason
            : 'Cliché reçu — vérification en cours par notre équipe.';
      }

      final prevChallenge = state.challengeResponse;
      final updatedSubmission = VerificationSubmission(
        id: response.verificationId,
        challengeCode: response.challenge.code,
        challengeLabel: response.challenge.label,
        status: response.status,
        aiProvider: response.aiProvider,
        aiConfidence: response.aiConfidence,
        aiReason: response.aiReason,
        reviewerNote: '',
        reviewedAt: '',
        createdAt: DateTime.now().toUtc().toIso8601String(),
      );

      state = state.copyWith(
        isSubmitting: false,
        clearPendingImage: true,
        lastSubmitResponse: response,
        challengeResponse: prevChallenge?.copyWith(
          verified225: response.verified225,
          trustScore: response.trustScore,
          latestVerification: updatedSubmission,
        ),
        infoMessage: response.status == 'rejected' ? null : message,
        errorMessage: response.status == 'rejected' ? message : null,
      );

      unawaited(loadChallenge(silent: true));
      return response;
    } on ApiException catch (e) {
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(isSubmitting: false, errorMessage: e.message);
      return null;
    } catch (_) {
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: 'Erreur lors de l’envoi du selfie. Veuillez réessayer.',
      );
      return null;
    }
  }

  Future<ReportResult?> reportUser({
    required String targetId,
    String reason = 'Comportement suspect ou arnaque',
    bool alsoBlock = true,
  }) async {
    state = state.copyWith(isReportingOrBlocking: true, clearError: true);
    try {
      final result = await _repo.reportUser(
        targetId: targetId,
        reason: reason,
        alsoBlock: alsoBlock,
      );
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(
        isReportingOrBlocking: false,
        infoMessage: alsoBlock
            ? 'Signalement envoyé et profil bloqué.'
            : 'Signalement envoyé à Bouclier Babi.',
      );
      return result;
    } on ApiException catch (e) {
      if (!ref.mounted) {
        rethrow;
      }
      state = state.copyWith(
        isReportingOrBlocking: false,
        errorMessage: e.message,
      );
      rethrow;
    } catch (_) {
      if (!ref.mounted) {
        rethrow;
      }
      const msg = 'Impossible d’envoyer le signalement.';
      state = state.copyWith(
        isReportingOrBlocking: false,
        errorMessage: msg,
      );
      throw const ApiException(code: 'SAFETY_REPORT_ERROR', message: msg);
    }
  }

  Future<bool> blockUser({
    required String targetId,
    String reason = "Bloqué par l'utilisateur",
  }) async {
    state = state.copyWith(isReportingOrBlocking: true, clearError: true);
    try {
      await _repo.blockUser(targetId: targetId, reason: reason);
      if (!ref.mounted) {
        return false;
      }
      state = state.copyWith(
        isReportingOrBlocking: false,
        infoMessage: 'Profil bloqué avec succès.',
      );
      return true;
    } on ApiException catch (e) {
      if (!ref.mounted) {
        rethrow;
      }
      state = state.copyWith(
        isReportingOrBlocking: false,
        errorMessage: e.message,
      );
      rethrow;
    } catch (_) {
      if (!ref.mounted) {
        rethrow;
      }
      const msg = 'Impossible de bloquer ce profil.';
      state = state.copyWith(
        isReportingOrBlocking: false,
        errorMessage: msg,
      );
      throw const ApiException(code: 'SAFETY_BLOCK_ERROR', message: msg);
    }
  }
}

final safetyControllerProvider =
    NotifierProvider<SafetyController, SafetyState>(SafetyController.new);
