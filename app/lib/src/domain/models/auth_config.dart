
/// How a node takes new people and signs them in (`auth.config`).
class AuthConfig {
  const AuthConfig({
    this.signup = 'open',
    this.emailVerify = false,
    this.google = false,
    this.googleClientId = '',
    this.apple = false,
  });

  factory AuthConfig.fromJson(Map<String, dynamic> json) => AuthConfig(
        signup: switch ('${json['signup'] ?? ''}'.trim().toLowerCase()) {
          'invite' => 'invite',
          'closed' => 'closed',
          _ => 'open',
        },
        emailVerify: json['email_verify'] == true,
        google: json['google'] == true,
        googleClientId: '${json['google_client_id'] ?? ''}'.trim(),
        apple: json['apple'] == true,
      );

  /// `open` (anyone), `invite` (only with an invite code) or `closed`.
  final String signup;

  /// A new account signs in only after its email is verified.
  final bool emailVerify;
  final bool google;
  final String googleClientId;
  final bool apple;

  bool get inviteOnly => signup == 'invite';
  bool get signupClosed => signup == 'closed';
}
