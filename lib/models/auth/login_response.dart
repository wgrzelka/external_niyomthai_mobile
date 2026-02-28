class LoginResponse {
  final String accessToken;
  final String refreshToken;
  final LoginCustomer customer;

  LoginResponse({
    required this.accessToken,
    required this.refreshToken,
    required this.customer,
  });

  factory LoginResponse.fromJson(Map<String, dynamic> json) {
    return LoginResponse(
      accessToken: json['accessToken'],
      refreshToken: json['refreshToken'],
      customer: LoginCustomer.fromJson(json['customer']),
    );
  }
}

class LoginCustomer {
  final int id;
  final String firstName;
  final String lastName;
  final String email;

  LoginCustomer({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.email,
  });

  factory LoginCustomer.fromJson(Map<String, dynamic> json) {
    return LoginCustomer(
      id: json['id'] is int ? json['id'] : int.parse(json['id'].toString()),
      firstName: json['firstName'] as String,
      lastName: json['lastName'] as String,
      email: json['email'] as String,
    );
  }
}
