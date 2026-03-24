import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../main.dart';
import '../models/profile.dart';
import '../../auth/providers/auth_provider.dart';

final profileProvider =
    FutureProvider.family<Profile?, String>((ref, userId) async {
  final data = await supabase
      .from('profiles')
      .select()
      .eq('id', userId)
      .maybeSingle();
  if (data == null) return null;
  return Profile.fromJson(data);
});

class ProfileEditorNotifier extends StateNotifier<AsyncValue<void>> {
  ProfileEditorNotifier(this.ref) : super(const AsyncData(null));
  final Ref ref;

  Future<void> updateProfile({
    String? fullName,
    String? bio,
    String? avatarUrl,
  }) async {
    state = const AsyncLoading();
    final userId = supabase.auth.currentUser!.id;
    state = await AsyncValue.guard(
      () => supabase.from('profiles').update({
        if (fullName != null) 'full_name': fullName,
        if (bio != null) 'bio': bio,
        if (avatarUrl != null) 'avatar_url': avatarUrl,
      }).eq('id', userId),
    );
    ref.invalidate(profileProvider(userId));
  }
}

final profileEditorProvider =
    StateNotifierProvider<ProfileEditorNotifier, AsyncValue<void>>(
  (ref) => ProfileEditorNotifier(ref),
);
