// To parse this JSON data, do
//
//     final welcome = welcomeFromJson(jsonString);

import 'dart:convert';

import 'package:acti_mobile/data/models/list_onbording_model.dart';

ProfileModel welcomeFromJson(String str) => ProfileModel.fromJson(json.decode(str));

String welcomeToJson(ProfileModel data) => json.encode(data.toJson());

class ProfileModel {
  final String id;
  final String? name;
  final String? surname;
  final String? email;
  final String? city;
  final String? bio;
  final bool isOrganization;
  final String? photoUrl;           // ← уже nullable
  final String status;
  final List<EventOnboarding> categories;
  final bool isEmailVerified;
  final bool isProfileCompleted;
  final bool? hideMyEvents;
  final bool? hideAttendedEvents;
  final bool notificationsEnabled;
  final double rating;              // ← сервер отдаёт 0.0

    

  ProfileModel({
    required this.id,
    required this.name,
    required this.surname,
    required this.email,
    required this.city,
    required this.bio,
    required this.isOrganization,
    required this.photoUrl,
    required this.status,
    required this.categories,
    required this.isEmailVerified,
    required this.isProfileCompleted,
    required this.notificationsEnabled,
    required this.hideMyEvents,
    required this.hideAttendedEvents,
    required this.rating,
  });


  factory ProfileModel.fromJson(Map<String, dynamic> j) => ProfileModel(
        id: j['id'],
        name: j['name'],
        surname: j['surname'],
        email: j['email'],
        city: j['city'],
        bio: j['bio'],
        isOrganization: j['is_organization'] ?? false,
        photoUrl: j['photo_url'],                 // null ок
        status: j['status'] ?? 'offline',
        categories: (j['categories'] as List)
            .map((e) => EventOnboarding.fromJson(e))
            .toList(),
        isEmailVerified: j['is_email_verified'] ?? false,
        isProfileCompleted: j['is_profile_completed'] ?? false,
        notificationsEnabled: j['notifications_enabled'] ?? true,
        hideMyEvents: j['hide_my_events'],
        hideAttendedEvents: j['hide_attended_events'],
        rating: (j['rating'] ?? 0).toDouble(),    // ← безопасно
      );

    Map<String, dynamic> toJson() => {
        "id": id,
        "name": name,
        "surname": surname,
        "email": email,
        "city": city,
        "bio": bio,
        "is_organization": isOrganization,
        "photo_url": photoUrl,
        "status": status,
        "categories": List<dynamic>.from(categories.map((x) => x.toJson())),
        "is_email_verified": isEmailVerified,
        "is_profile_completed": isProfileCompleted,
        "notifications_enabled": notificationsEnabled,
    };
}

