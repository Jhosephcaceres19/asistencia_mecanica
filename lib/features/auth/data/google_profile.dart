import 'package:supabase_flutter/supabase_flutter.dart';

String? googleAvatarUrl(User user) {
  final sources = <Map<String, dynamic>>[];
  final metadata = user.userMetadata;
  if (metadata != null) sources.add(metadata);
  for (final identity in user.identities ?? const <UserIdentity>[]) {
    if (identity.provider == 'google' && identity.identityData != null) {
      sources.add(identity.identityData!);
    }
  }

  for (final source in sources) {
    for (final key in const [
      'avatar_url',
      'picture',
      'picture_url',
      'photo_url',
    ]) {
      final value = source[key]?.toString().trim();
      if (value == null || value.isEmpty) continue;
      final uri = Uri.tryParse(value);
      if (uri != null &&
          uri.hasAuthority &&
          (uri.scheme == 'https' || uri.scheme == 'http')) {
        return value;
      }
    }
  }
  return null;
}
