import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/network/api_exception.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/data/auth_models.dart';
import '../../safety/application/safety_controller.dart';
import '../../safety/data/safety_image_validator.dart';
import '../../voice/data/voice_models.dart';
import '../data/profile_models.dart';
import '../data/profile_repository.dart';

class ProfileState {
  const ProfileState({
    this.isSavingProfile = false,
    this.isUploadingAvatar = false,
    this.isUploadingVoice = false,
    this.isUpdatingPassport = false,
    this.isTogglingIncognito = false,
    this.isActivatingBoost = false,
    this.isChangingPassword = false,
    this.isDeletingAccount = false,
    this.errorMessage,
    this.successMessage,
  });

  final bool isSavingProfile;
  final bool isUploadingAvatar;
  final bool isUploadingVoice;
  final bool isUpdatingPassport;
  final bool isTogglingIncognito;
  final bool isActivatingBoost;
  final bool isChangingPassword;
  final bool isDeletingAccount;
  final String? errorMessage;
  final String? successMessage;

  bool get isBusy =>
      isSavingProfile ||
      isUploadingAvatar ||
      isUploadingVoice ||
      isUpdatingPassport ||
      isTogglingIncognito ||
      isActivatingBoost ||
      isChangingPassword ||
      isDeletingAccount;

  ProfileState copyWith({
    bool? isSavingProfile,
    bool? isUploadingAvatar,
    bool? isUploadingVoice,
    bool? isUpdatingPassport,
    bool? isTogglingIncognito,
    bool? isActivatingBoost,
    bool? isChangingPassword,
    bool? isDeletingAccount,
    String? errorMessage,
    bool clearError = false,
    String? successMessage,
    bool clearSuccess = false,
  }) {
    return ProfileState(
      isSavingProfile: isSavingProfile ?? this.isSavingProfile,
      isUploadingAvatar: isUploadingAvatar ?? this.isUploadingAvatar,
      isUploadingVoice: isUploadingVoice ?? this.isUploadingVoice,
      isUpdatingPassport: isUpdatingPassport ?? this.isUpdatingPassport,
      isTogglingIncognito: isTogglingIncognito ?? this.isTogglingIncognito,
      isActivatingBoost: isActivatingBoost ?? this.isActivatingBoost,
      isChangingPassword: isChangingPassword ?? this.isChangingPassword,
      isDeletingAccount: isDeletingAccount ?? this.isDeletingAccount,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      successMessage:
          clearSuccess ? null : (successMessage ?? this.successMessage),
    );
  }
}

class ProfileController extends Notifier<ProfileState> {
  static const int minAvatarBytes = 12;
  static const int maxAvatarBytes = 2 * 1024 * 1024;

  ProfileRepository get _repo => ref.read(profileRepositoryProvider);
  ImagePickerPort get _picker => ref.read(imagePickerPortProvider);

  @override
  ProfileState build() => const ProfileState();

  void clearMessages() {
    state = state.copyWith(clearError: true, clearSuccess: true);
  }

  Future<UserSelf> updateProfile(ProfileUpdateRequest request) async {
    state = state.copyWith(
      isSavingProfile: true,
      clearError: true,
      clearSuccess: true,
    );
    try {
      final user = await _repo.updateProfile(request);
      if (!ref.mounted) {
        return user;
      }
      ref.read(authControllerProvider.notifier).updateUser(user);
      state = state.copyWith(
        isSavingProfile: false,
        successMessage: 'Profil et quiz Vrai Babi enregistrés !',
      );
      return user;
    } on ApiException catch (e) {
      if (!ref.mounted) {
        rethrow;
      }
      state = state.copyWith(isSavingProfile: false, errorMessage: e.message);
      rethrow;
    } catch (_) {
      if (!ref.mounted) {
        rethrow;
      }
      const msg = 'Impossible d’enregistrer votre profil.';
      state = state.copyWith(isSavingProfile: false, errorMessage: msg);
      throw const ApiException(code: 'PROFILE_UPDATE_ERROR', message: msg);
    }
  }

  Future<AvatarUploadResponse?> pickAndUploadAvatar({
    ImageSource source = ImageSource.gallery,
  }) async {
    state = state.copyWith(clearError: true, clearSuccess: true);
    try {
      final bytes = await _picker.pickImageBytes(
        source: source,
        maxWidth: 1080,
        maxHeight: 1080,
        imageQuality: 85,
      );
      if (!ref.mounted || bytes == null) {
        return null;
      }
      return await uploadAvatarBytes(bytes);
    } on ApiException {
      rethrow;
    } on ImageValidationException catch (e) {
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(errorMessage: e.message);
      return null;
    } catch (_) {
      if (!ref.mounted) {
        return null;
      }
      state = state.copyWith(
        errorMessage: 'Impossible de charger la photo sélectionnée.',
      );
      return null;
    }
  }

  Future<AvatarUploadResponse> uploadAvatarBytes(Uint8List bytes) async {
    final validated = validateAndEncodeImage(
      bytes,
      minBytes: minAvatarBytes,
      maxBytes: maxAvatarBytes,
      tooSmallMessage: 'Fichier photo trop petit ou corrompu.',
      tooLargeMessage: 'Photo trop volumineuse (max 2 Mo).',
      invalidFormatMessage:
          'Format photo invalide (JPEG, PNG ou WebP uniquement).',
    );

    state = state.copyWith(
      isUploadingAvatar: true,
      clearError: true,
      clearSuccess: true,
    );
    try {
      final res = await _repo.uploadAvatar(validated.dataUri);
      if (!ref.mounted) {
        return res;
      }
      ref.read(authControllerProvider.notifier).updateUser(res.user);
      state = state.copyWith(
        isUploadingAvatar: false,
        successMessage: 'Photo de profil mise à jour !',
      );
      return res;
    } on ApiException catch (e) {
      if (!ref.mounted) {
        rethrow;
      }
      state = state.copyWith(isUploadingAvatar: false, errorMessage: e.message);
      rethrow;
    } catch (_) {
      if (!ref.mounted) {
        rethrow;
      }
      const msg = 'Impossible d’envoyer votre photo de profil.';
      state = state.copyWith(isUploadingAvatar: false, errorMessage: msg);
      throw const ApiException(code: 'AVATAR_UPLOAD_ERROR', message: msg);
    }
  }

  Future<VoiceUploadResponse> uploadVoice(RecordedClip clip) async {
    state = state.copyWith(
      isUploadingVoice: true,
      clearError: true,
      clearSuccess: true,
    );
    try {
      final res = await _repo.uploadVoice(clip);
      if (!ref.mounted) {
        return res;
      }
      ref.read(authControllerProvider.notifier).updateUser(res.user);
      state = state.copyWith(
        isUploadingVoice: false,
        successMessage: 'Bio vocale enregistrée !',
      );
      return res;
    } on ApiException catch (e) {
      if (!ref.mounted) {
        rethrow;
      }
      state = state.copyWith(isUploadingVoice: false, errorMessage: e.message);
      rethrow;
    } catch (_) {
      if (!ref.mounted) {
        rethrow;
      }
      const msg = 'Impossible d’envoyer votre bio vocale.';
      state = state.copyWith(isUploadingVoice: false, errorMessage: msg);
      throw const ApiException(code: 'VOICE_UPLOAD_ERROR', message: msg);
    }
  }

  Future<UserSelf> updatePassport(PassportUpdateRequest request) async {
    state = state.copyWith(
      isUpdatingPassport: true,
      clearError: true,
      clearSuccess: true,
    );
    try {
      final user = await _repo.updatePassport(request);
      if (!ref.mounted) {
        return user;
      }
      ref.read(authControllerProvider.notifier).updateUser(user);
      state = state.copyWith(
        isUpdatingPassport: false,
        successMessage: request.active
            ? 'Passeport Babi activé pour ${request.targetCity} !'
            : 'Passeport Babi désactivé.',
      );
      return user;
    } on ApiException catch (e) {
      if (!ref.mounted) {
        rethrow;
      }
      state = state.copyWith(
        isUpdatingPassport: false,
        errorMessage: e.message,
      );
      rethrow;
    } catch (_) {
      if (!ref.mounted) {
        rethrow;
      }
      const msg = 'Impossible de mettre à jour le Passeport Babi.';
      state = state.copyWith(isUpdatingPassport: false, errorMessage: msg);
      throw const ApiException(code: 'PASSPORT_UPDATE_ERROR', message: msg);
    }
  }

  Future<UserSelf> toggleIncognito() async {
    state = state.copyWith(
      isTogglingIncognito: true,
      clearError: true,
      clearSuccess: true,
    );
    try {
      final user = await _repo.toggleIncognito();
      if (!ref.mounted) {
        return user;
      }
      ref.read(authControllerProvider.notifier).updateUser(user);
      state = state.copyWith(
        isTogglingIncognito: false,
        successMessage: user.incognito
            ? 'Mode Incognito activé.'
            : 'Profil visible dans la découverte.',
      );
      return user;
    } on ApiException catch (e) {
      if (!ref.mounted) {
        rethrow;
      }
      state = state.copyWith(
        isTogglingIncognito: false,
        errorMessage: e.message,
      );
      rethrow;
    } catch (_) {
      if (!ref.mounted) {
        rethrow;
      }
      const msg = 'Impossible de modifier le mode Incognito.';
      state = state.copyWith(isTogglingIncognito: false, errorMessage: msg);
      throw const ApiException(code: 'INCOGNITO_TOGGLE_ERROR', message: msg);
    }
  }

  Future<UserSelf> activateBoost() async {
    state = state.copyWith(
      isActivatingBoost: true,
      clearError: true,
      clearSuccess: true,
    );
    try {
      final user = await _repo.activateBoost();
      if (!ref.mounted) {
        return user;
      }
      ref.read(authControllerProvider.notifier).updateUser(user);
      state = state.copyWith(
        isActivatingBoost: false,
        successMessage: 'Boost Tête d’affiche activé pour 24h !',
      );
      return user;
    } on ApiException catch (e) {
      if (!ref.mounted) {
        rethrow;
      }
      state = state.copyWith(
        isActivatingBoost: false,
        errorMessage: e.message,
      );
      rethrow;
    } catch (_) {
      if (!ref.mounted) {
        rethrow;
      }
      const msg = 'Impossible d’activer le Boost 24h.';
      state = state.copyWith(isActivatingBoost: false, errorMessage: msg);
      throw const ApiException(code: 'BOOST_ACTIVATE_ERROR', message: msg);
    }
  }

  Future<String> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    state = state.copyWith(
      isChangingPassword: true,
      clearError: true,
      clearSuccess: true,
    );
    try {
      final message = await _repo.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      if (!ref.mounted) {
        return message;
      }
      state = state.copyWith(
        isChangingPassword: false,
        successMessage: 'Mot de passe mis à jour avec succès !',
      );
      return message;
    } on ApiException catch (e) {
      if (!ref.mounted) {
        rethrow;
      }
      state = state.copyWith(
        isChangingPassword: false,
        errorMessage: e.message,
      );
      rethrow;
    } catch (_) {
      if (!ref.mounted) {
        rethrow;
      }
      const msg = 'Impossible de modifier votre mot de passe.';
      state = state.copyWith(isChangingPassword: false, errorMessage: msg);
      throw const ApiException(code: 'CHANGE_PASSWORD_ERROR', message: msg);
    }
  }

  Future<void> deleteAccount({required String password}) async {
    state = state.copyWith(
      isDeletingAccount: true,
      clearError: true,
      clearSuccess: true,
    );
    try {
      await _repo.deleteAccount(password: password);
      await ref.read(authControllerProvider.notifier).logout();
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        isDeletingAccount: false,
        successMessage: 'Compte et données définitivement supprimés.',
      );
    } on ApiException catch (e) {
      if (!ref.mounted) {
        rethrow;
      }
      state = state.copyWith(
        isDeletingAccount: false,
        errorMessage: e.message,
      );
      rethrow;
    } catch (_) {
      if (!ref.mounted) {
        rethrow;
      }
      const msg = 'Impossible de supprimer votre compte.';
      state = state.copyWith(isDeletingAccount: false, errorMessage: msg);
      throw const ApiException(code: 'DELETE_ACCOUNT_ERROR', message: msg);
    }
  }
}

final profileControllerProvider =
    NotifierProvider<ProfileController, ProfileState>(ProfileController.new);
