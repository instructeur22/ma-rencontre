import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/akwaba_theme.dart';
import '../../../auth/application/auth_controller.dart';
import '../../../auth/data/auth_models.dart';
import '../../../auth/data/phone_validator.dart';
import '../../application/profile_controller.dart';
import '../../data/profile_models.dart';

class ProfileEditForm extends ConsumerStatefulWidget {
  const ProfileEditForm({super.key});

  static const List<String> intentions = <String>[
    'Mariage & Valeurs',
    'Relation sérieuse',
    'Sorties & Découverte',
    'Connexion Diaspora-Pays',
  ];

  static const List<String> tonightMoodChoices = <String>[
    'Café posé à Cocody Deux-Plateaux',
    'Sunset sur Rooftop Zone 4',
    'Escapade plage à Grand-Bassam / Assinie',
    'Attiéké poisson ou grillades en maquis chic',
  ];

  @override
  ConsumerState<ProfileEditForm> createState() => _ProfileEditFormState();
}

class _ProfileEditFormState extends ConsumerState<ProfileEditForm> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _ageController;
  late final TextEditingController _professionController;
  late final TextEditingController _bioController;
  late final TextEditingController _secretPromptController;
  late final TextEditingController _tagsController;

  late String _commune;
  late String _intention;
  late String _lookingFor;
  late bool _tonightAvailable;
  late String _tonightMood;
  late Map<String, String> _vraiBabi;
  String? _selectedPresetAvatarUrl;
  String? _lastSyncedAvatarUrl;
  String? _syncedUserId;
  bool? _lastSyncedTonightAvailable;
  String? _lastSyncedTonightMood;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _ageController = TextEditingController();
    _professionController = TextEditingController();
    _bioController = TextEditingController();
    _secretPromptController = TextEditingController();
    _tagsController = TextEditingController();
    _commune = 'Cocody • Riviera';
    _intention = ProfileEditForm.intentions[1];
    _lookingFor = 'women';
    _tonightAvailable = false;
    _tonightMood = ProfileEditForm.tonightMoodChoices.first;
    _vraiBabi = <String, String>{};
  }

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    _professionController.dispose();
    _bioController.dispose();
    _secretPromptController.dispose();
    _tagsController.dispose();
    super.dispose();
  }

  void _syncFromUser(UserSelf user, AppMeta meta) {
    final serverTonightMood =
        ProfileEditForm.tonightMoodChoices.contains(user.tonightMood)
            ? user.tonightMood
            : ProfileEditForm.tonightMoodChoices.first;

    if (_syncedUserId != user.id) {
      _syncedUserId = user.id;
      _nameController.text = user.name;
      _ageController.text = user.age.toString();
      _professionController.text = user.profession;
      _bioController.text = user.bio;
      _secretPromptController.text = user.secretPrompt;
      _tagsController.text = user.tags.join(', ');

      final allLocations = <String>[
        ...meta.communes,
        ...meta.cities,
        ...meta.diasporaHubs,
      ];
      _commune = allLocations.contains(user.commune)
          ? user.commune
          : allLocations.first;
      _intention = ProfileEditForm.intentions.contains(user.intention)
          ? user.intention
          : ProfileEditForm.intentions[1];
      _lookingFor = <String>['women', 'men', 'everyone'].contains(user.lookingFor)
          ? user.lookingFor
          : 'everyone';
      _tonightAvailable = user.tonightAvailable;
      _tonightMood = serverTonightMood;
      _lastSyncedTonightAvailable = user.tonightAvailable;
      _lastSyncedTonightMood = serverTonightMood;
      _vraiBabi = Map<String, String>.from(user.vraiBabi);
      _lastSyncedAvatarUrl = user.avatarUrl;
      _selectedPresetAvatarUrl =
          user.avatarUrl.startsWith('/assets/profiles/') ? user.avatarUrl : null;
      return;
    }

    if (user.avatarUrl != _lastSyncedAvatarUrl) {
      final lastSyncedPreset = _lastSyncedAvatarUrl != null &&
              _lastSyncedAvatarUrl!.startsWith('/assets/profiles/')
          ? _lastSyncedAvatarUrl
          : null;
      if (_selectedPresetAvatarUrl == lastSyncedPreset) {
        _selectedPresetAvatarUrl =
            user.avatarUrl.startsWith('/assets/profiles/')
                ? user.avatarUrl
                : null;
      }
      _lastSyncedAvatarUrl = user.avatarUrl;
    }

    if (user.tonightAvailable != _lastSyncedTonightAvailable) {
      if (_tonightAvailable == _lastSyncedTonightAvailable) {
        _tonightAvailable = user.tonightAvailable;
      }
      _lastSyncedTonightAvailable = user.tonightAvailable;
    }
    if (serverTonightMood != _lastSyncedTonightMood) {
      if (_tonightMood == _lastSyncedTonightMood) {
        _tonightMood = serverTonightMood;
      }
      _lastSyncedTonightMood = serverTonightMood;
    }
  }

  Future<void> _pickAvatar(ImageSource source) async {
    try {
      final res = await ref
          .read(profileControllerProvider.notifier)
          .pickAndUploadAvatar(source: source);
      if (!mounted) {
        return;
      }
      if (res != null) {
        setState(() => _selectedPresetAvatarUrl = null);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Photo de profil mise à jour !')),
        );
      } else {
        final errorMsg = ref.read(profileControllerProvider).errorMessage;
        if (errorMsg != null && errorMsg.isNotEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(errorMsg)),
          );
        }
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    }
  }

  Future<void> _submitProfile() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    final authState = ref.read(authControllerProvider);
    final user = authState.user;
    if (user == null) {
      return;
    }

    final parsedAge = int.tryParse(_ageController.text.trim()) ?? user.age;
    final tags = _tagsController.text
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .take(12)
        .toList(growable: false);

    final includePreset = authState.publicConfig.demoEnabled &&
        _selectedPresetAvatarUrl != null &&
        _selectedPresetAvatarUrl!.startsWith('/assets/profiles/');

    final request = ProfileUpdateRequest(
      name: _nameController.text.trim(),
      age: parsedAge,
      gender: user.gender,
      lookingFor: _lookingFor,
      commune: _commune,
      city: resolveCityFromCommune(_commune, authState.meta),
      intention: _intention,
      profession: _professionController.text.trim(),
      bio: _bioController.text.trim(),
      secretPrompt: _secretPromptController.text.trim(),
      avatarUrl: includePreset ? _selectedPresetAvatarUrl : null,
      tags: tags,
      vraiBabi: Map<String, String>.from(_vraiBabi),
      tonightAvailable: _tonightAvailable,
      tonightMood: _tonightMood,
    );

    try {
      await ref.read(profileControllerProvider.notifier).updateProfile(request);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profil et quiz Vrai Babi enregistrés !'),
          ),
        );
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final profileState = ref.watch(profileControllerProvider);
    final appConfig = ref.watch(appConfigProvider);
    final user = authState.user;
    if (user == null) {
      return const SizedBox.shrink();
    }

    final meta = authState.meta;
    _syncFromUser(user, meta);

    final allLocations = <String>[
      ...meta.communes,
      ...meta.cities,
      ...meta.diasporaHubs,
    ];
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(
                    Icons.edit_note_rounded,
                    color: AkwabaColors.terracotta,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Mon Profil & Quiz Vrai Babi',
                      style: textTheme.titleLarge,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'Photo de profil',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AkwabaColors.ink,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  OutlinedButton.icon(
                    key: const Key('profile_upload_avatar_gallery_button'),
                    onPressed: profileState.isUploadingAvatar
                        ? null
                        : () => _pickAvatar(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined, size: 18),
                    label: Text(
                      profileState.isUploadingAvatar
                          ? 'Envoi photo...'
                          : 'Importer une photo',
                    ),
                  ),
                  OutlinedButton.icon(
                    key: const Key('profile_upload_avatar_camera_button'),
                    onPressed: profileState.isUploadingAvatar
                        ? null
                        : () => _pickAvatar(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt_outlined, size: 18),
                    label: const Text('Prendre une photo'),
                  ),
                ],
              ),
              if (authState.publicConfig.demoEnabled &&
                  meta.avatarPresets.isNotEmpty) ...<Widget>[
                const SizedBox(height: 10),
                const Text(
                  'Ou choisir un portrait démo :',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AkwabaColors.inkSoft,
                  ),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  height: 64,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: meta.avatarPresets.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final preset = meta.avatarPresets[index];
                      final selected = _selectedPresetAvatarUrl == preset.url;
                      final resolved = appConfig.resolveMediaUrl(preset.url);
                      return GestureDetector(
                        onTap: () => setState(
                          () => _selectedPresetAvatarUrl = preset.url,
                        ),
                        child: Container(
                          width: 56,
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: selected
                                  ? AkwabaColors.terracotta
                                  : AkwabaColors.border,
                              width: selected ? 2 : 1,
                            ),
                          ),
                          child: Column(
                            children: <Widget>[
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: resolved != null
                                      ? CachedNetworkImage(
                                          imageUrl: resolved,
                                          fit: BoxFit.cover,
                                          width: 48,
                                          errorWidget: (_, _, _) => Center(
                                            child: Text(
                                              preset.label.substring(0, 1),
                                            ),
                                          ),
                                        )
                                      : Center(
                                          child: Text(
                                            preset.label.substring(0, 1),
                                          ),
                                        ),
                                ),
                              ),
                              Text(
                                preset.label,
                                style: const TextStyle(fontSize: 9),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Material(
                color: AkwabaColors.surfaceTinted,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AkwabaRadii.sm),
                  side: const BorderSide(color: AkwabaColors.border),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      SwitchListTile(
                        key: const Key('profile_tonight_switch'),
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Disponible ce soir (Ce Soir)',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: const Text(
                          'Apparaître dans le radar des sorties de ce soir.',
                        ),
                        value: _tonightAvailable,
                        onChanged: (value) =>
                            setState(() => _tonightAvailable = value),
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        key: const Key('profile_tonight_mood_dropdown'),
                        initialValue: _tonightMood,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Humeur Ce Soir',
                        ),
                        items: ProfileEditForm.tonightMoodChoices.map((mood) {
                          return DropdownMenuItem<String>(
                            value: mood,
                            child: Text(mood, overflow: TextOverflow.ellipsis),
                          );
                        }).toList(growable: false),
                        onChanged: (value) {
                          if (value != null) {
                            setState(() => _tonightMood = value);
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      key: const Key('profile_name_field'),
                      controller: _nameController,
                      decoration: const InputDecoration(labelText: 'Prénom'),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Prénom requis' : null,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      key: const Key('profile_age_field'),
                      controller: _ageController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Âge'),
                      validator: (v) {
                        final age = int.tryParse((v ?? '').trim());
                        if (age == null || age < 18 || age > 100) {
                          return '18–100';
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                key: const Key('profile_commune_dropdown'),
                initialValue: _commune,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Commune / Hub'),
                items: allLocations.map((loc) {
                  return DropdownMenuItem<String>(
                    value: loc,
                    child: Text(loc, overflow: TextOverflow.ellipsis),
                  );
                }).toList(growable: false),
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _commune = value);
                  }
                },
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                key: const Key('profile_intention_dropdown'),
                initialValue: _intention,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Intention'),
                items: ProfileEditForm.intentions.map((intent) {
                  return DropdownMenuItem<String>(
                    value: intent,
                    child: Text(intent, overflow: TextOverflow.ellipsis),
                  );
                }).toList(growable: false),
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _intention = value);
                  }
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                key: const Key('profile_profession_field'),
                controller: _professionController,
                decoration:
                    const InputDecoration(labelText: 'Activité / Métier'),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                key: const Key('profile_looking_for_dropdown'),
                initialValue: _lookingFor,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Je souhaite rencontrer',
                ),
                items: const <DropdownMenuItem<String>>[
                  DropdownMenuItem<String>(
                    value: 'women',
                    child: Text('Des femmes'),
                  ),
                  DropdownMenuItem<String>(
                    value: 'men',
                    child: Text('Des hommes'),
                  ),
                  DropdownMenuItem<String>(
                    value: 'everyone',
                    child: Text('Tout le monde'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _lookingFor = value);
                  }
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                key: const Key('profile_bio_field'),
                controller: _bioController,
                maxLines: 3,
                maxLength: 1000,
                decoration: const InputDecoration(labelText: 'Ma bio'),
              ),
              const SizedBox(height: 10),
              TextFormField(
                key: const Key('profile_secret_prompt_field'),
                controller: _secretPromptController,
                maxLines: 2,
                maxLength: 300,
                decoration: const InputDecoration(
                  labelText: 'Ce qui me fait craquer (brise-glace)',
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                key: const Key('profile_tags_field'),
                controller: _tagsController,
                decoration: const InputDecoration(
                  labelText: "Centres d'intérêt (séparés par des virgules)",
                  hintText: 'Ex: Architecture, Zouglou, Grand-Bassam',
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Quiz Culturel « Vrai Babi » (alimente votre score d’alchimie)',
                style: textTheme.titleMedium,
              ),
              const SizedBox(height: 10),
              ...meta.vraiBabiQuestions.map((q) {
                final currentVal = _vraiBabi[q.key];
                final validValue =
                    (currentVal != null && q.options.contains(currentVal))
                        ? currentVal
                        : null;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: DropdownButtonFormField<String>(
                    key: Key('vrai_babi_${q.key}_dropdown'),
                    initialValue: validValue,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: q.label),
                    items: q.options.map((opt) {
                      return DropdownMenuItem<String>(
                        value: opt,
                        child: Text(opt, overflow: TextOverflow.ellipsis),
                      );
                    }).toList(growable: false),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _vraiBabi[q.key] = value);
                      }
                    },
                  ),
                );
              }),
              const SizedBox(height: 8),
              FilledButton.icon(
                key: const Key('profile_save_button'),
                onPressed: profileState.isSavingProfile ? null : _submitProfile,
                icon: profileState.isSavingProfile
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.save_outlined),
                label: Text(
                  profileState.isSavingProfile
                      ? 'Enregistrement...'
                      : 'Enregistrer mon profil',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
