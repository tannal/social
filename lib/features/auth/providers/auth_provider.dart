import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../main.dart';

final authStateProvider = StreamProvider<AuthState>((ref) {
  return supabase.auth.onAuthStateChange;
});

final currentUserProvider = Provider<User?>((ref) {
  return supabase.auth.currentUser;
});

class AuthNotifier extends StateNotifier<AsyncValue<void>> {
  AuthNotifier() : super(const AsyncData(null));

  Future<void> signInWithEmail(String email, String password) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => supabase.auth.signInWithPassword(
        email: email,
        password: password,
      ),
    );
  }

  Future<void> signUpWithEmail(
      String email, String password, String username) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => supabase.auth.signUp(
        email: email,
        password: password,
        data: {'username': username},
      ),
    );
  }

  Future<void> signOut() async {
    await supabase.auth.signOut();
  }
}

final authNotifierProvider =
    StateNotifierProvider<AuthNotifier, AsyncValue<void>>(
  (ref) => AuthNotifier(),
);
