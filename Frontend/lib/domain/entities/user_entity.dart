import 'dart:convert';

class UserEntity {
  final String username;
  final String? token;

  UserEntity({
    required this.username,
    this.token,
  });

  factory UserEntity.fromJson(Map<String, dynamic> json) {
    return UserEntity(
      username: json['username'] as String,
      token: json['token'] as String?,
    );
  }

  /// Usuario de un JWT guardado, o null si venció o no se puede leer.
  static UserEntity? fromToken(String token) {
    try {
      final payload = utf8.decode(base64Url.decode(base64Url.normalize(token.split('.')[1])));
      final claims = jsonDecode(payload) as Map<String, dynamic>;
      final expiration = DateTime.fromMillisecondsSinceEpoch((claims['exp'] as num).toInt() * 1000);
      if (!expiration.isAfter(DateTime.now())) return null;
      return UserEntity(username: claims['username'] as String, token: token);
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic> toJson() {
    return {
      'username': username,
      'token': token,
    };
  }
}