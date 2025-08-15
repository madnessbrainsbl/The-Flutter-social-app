import 'dart:io';
import 'dart:ui';
import 'dart:developer' as developer;

import 'package:acti_mobile/configs/colors.dart';
import 'package:acti_mobile/configs/constants.dart';
import 'package:acti_mobile/configs/function.dart';
import 'package:acti_mobile/data/models/profile_model.dart';
import 'package:acti_mobile/data/models/similiar_users_model.dart';
import 'package:acti_mobile/domain/api/events/events_api.dart';
import 'package:acti_mobile/domain/bloc/profile/profile_bloc.dart';
import 'package:acti_mobile/presentation/screens/initial/initial_screen.dart';
import 'package:acti_mobile/presentation/screens/maps/map/map_screen.dart';
import 'package:acti_mobile/presentation/screens/maps/public_user/screen/public_user_screen.dart';
import 'package:acti_mobile/presentation/screens/profile/notifications/notifications_screen.dart';
import 'package:acti_mobile/presentation/screens/profile/notifications/notifications_screen.dart';
import 'package:acti_mobile/presentation/screens/profile/settings/settings_screen.dart';
import 'package:acti_mobile/presentation/screens/profile/similar_users/similar_users_screen.dart';
import 'package:acti_mobile/presentation/widgets/blurred.dart';
import 'package:acti_mobile/presentation/widgets/popup_profile_buttons.dart';
import 'package:acti_mobile/presentation/widgets/build_interest_chip.dart';
import 'package:acti_mobile/presentation/widgets/loader_widget.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:acti_mobile/presentation/widgets/resend_email_button.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../update_profile/update_profile_screen.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:acti_mobile/domain/repositories/categories_repository.dart';
import 'package:acti_mobile/configs/storage.dart';

class ProfileMenuScreen extends StatefulWidget {
  final Function(bool)? onSettingsChanged;
  const ProfileMenuScreen({super.key, this.onSettingsChanged});

  @override
  State<ProfileMenuScreen> createState() => _ProfileMenuScreenState();
}

class SettingsPageProvider extends ChangeNotifier {
  int currentPage = 0; // 0 - main, 1 - соглашение, 2 - политика и т.д.
  bool notificationsEnabled = false;
  int? openedFaqIndex;

  void setPage(int page) {
    currentPage = page;
    notifyListeners();
  }

  void setNotifications(bool value) {
    notificationsEnabled = value;
    notifyListeners();
  }

  void setOpenedFaqIndex(int? idx) {
    openedFaqIndex = idx;
    notifyListeners();
  }
}

class _ProfileMenuScreenState extends State<ProfileMenuScreen> {
  bool isLoading = false;
  bool profileLoaded = false;
  late ProfileModel profileModel;
  late List<SimiliarUsersModel> similiarUsersModel;

  @override
  void initState() {
    initialize();
    super.initState();
  }

  initialize() {
    if (!mounted) return;
    setState(() {
      isLoading = true;
    });
    context.read<ProfileBloc>().add(ProfileGetEvent());
  }

  void _openSettingsPage() {
    if (widget.onSettingsChanged != null) {
      widget.onSettingsChanged!(true); // true = перейти на настройки (индекс 6)
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<ProfileBloc, ProfileState>(
      listener: (context, state) async {
        if (state is ProfileLogoutState || state is ProfileDeleteState) {
          if (!mounted) return;
          setState(() {
            isLoading = false;
          });
        }
        if (state is ProfileGotState) {
          final emailVerified = state.profileModel.isEmailVerified;

          if (emailVerified) {
            final storage = SecureStorageService();
            await storage.setUserVerified(true);
          }

          if (!mounted) return;
          setState(() {
            profileModel = state.profileModel;
            similiarUsersModel = state.similiarUsersModel;
            profileLoaded = true;
            isLoading = false;
          });
        }
        if (state is ProfileLogoutErrorState ||
            state is ProfileDeleteErrorState) {
          if (!mounted) return;
          setState(() {
            isLoading = false;
          });

          final msg = state is ProfileLogoutErrorState
              ? state.message
              : 'Ошибка при удалении аккаунта';
          
          debugPrint('[LOGOUT ERROR] $msg');

          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text('Ошибка выхода: $msg')));
        }
        if (state is ProfileGotErrorState) {
          if (!mounted) return;
          setState(() {
            isLoading = false;
          });
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text('Ошибка')));
        }
      },
      child: isLoading
          ? LoaderWidget()
          : Scaffold(
              backgroundColor: Colors.white,
              body: Stack(
                children: [
                  Positioned.fill(
                    child: Column(
                      children: [
                        Stack(
                          children: [
                            profileModel.photoUrl != null
                                ? Image.network(profileModel.photoUrl!,
                                    width: double.infinity,
                                    height: 350,
                                    fit: BoxFit.cover, loadingBuilder:
                                        (BuildContext context, Widget child,
                                            ImageChunkEvent? loadingProgress) {
                                    if (loadingProgress == null) return child;
                                    return SizedBox(
                                      height: 350,
                                      child: Center(
                                        child: CircularProgressIndicator(
                                          color: mainBlueColor,
                                          value: loadingProgress
                                                      .expectedTotalBytes !=
                                                  null
                                              ? loadingProgress
                                                      .cumulativeBytesLoaded /
                                                  loadingProgress
                                                      .expectedTotalBytes!
                                              : null,
                                        ),
                                      ),
                                    );
                                  })
                                : Image.asset(
                                    'assets/images/image_profile.png',
                                    width: double.infinity,
                                    height: 350,
                                    fit: BoxFit.cover,
                                  ),
                            Positioned.fill(
                              child: Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.center,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.transparent,
                                      Colors.black.withOpacity(0.6),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                                top: 48,
                                right: 10,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.start,
                                  children: [
                                    SizedBox(
                                      width: 40,
                                      height: 40,
                                      child: InkWell(
                                        onTap: () async {
                                          if (profileModel.isEmailVerified) {
                                            await Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                    builder: (_) =>
                                                        NotificationsScreen()));
                                          } else {
                                            showAlertOKDialog(context, null,
                                                isTitled: true,
                                                title: 'Подтвердите почту');
                                          }
                                        },
                                        child: Icon(
                                            Icons.notifications_none_outlined,
                                            color: Colors.white),
                                      ),
                                    ),
                                    PopUpProfileButtons(
                                      deleteFunction: () {
                                        if (!mounted) return;
                                        setState(() {
                                          isLoading = true;
                                        });
                                        context
                                            .read<ProfileBloc>()
                                            .add(ProfileLogoutEvent(context));
                                      },
                                      editFunction: () async {
                                        await Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                                builder: (_) =>
                                                    UpdateProfileScreen(
                                                      profileModel:
                                                          profileModel,
                                                    )));
                                      },
                                      settingsFunction: _openSettingsPage,
                                    ),
                                  ],
                                )),
                            Positioned(
                              bottom: 0,
                              left: 0,
                              right: 0,
                              child: ClipRRect(
                                child: Container(
                                  height: 120,
                                  padding: const EdgeInsets.only(
                                      left: 20, right: 20, top: 10),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        profileModel.surname != null &&
                                                profileModel.surname != ""
                                            ? '${capitalize(profileModel.surname!)} ${capitalize(profileModel.name!)}'
                                            : capitalize(profileModel.name ??
                                                'Неизвестное имя'),
                                        style: TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 32,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                        ),
                                      ),
                                      SizedBox(height: 4),
                                      Text(
                                        capitalize(profileModel.status),
                                        style: TextStyle(
                                          fontSize: 20,
                                          fontFamily: 'Inter',
                                          fontWeight: FontWeight.w700,
                                          color: Colors.white.withOpacity(0.5),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                                bottom: 0,
                                left: 0,
                                right: 0,
                                child: Container(
                                  width: MediaQuery.of(context).size.width,
                                  height: 20,
                                  decoration: BoxDecoration(
                                      borderRadius: BorderRadius.only(
                                          topLeft: Radius.circular(20),
                                          topRight: Radius.circular(20)),
                                      color: Colors.white),
                                )),
                          ],
                        ),
                        Expanded(
                          child: SingleChildScrollView(
                            physics: AlwaysScrollableScrollPhysics(),
                            child: Container(
                              width: MediaQuery.of(context).size.width,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 25, vertical: 5),
                              decoration: const BoxDecoration(
                                color: Colors.white,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  


                                  // if (profileLoaded && (!profileModel.isProfileCompleted || !profileModel.isEmailVerified)) ...[
                                  //   Container(
                                  //     margin: const EdgeInsets.only(bottom: 20),
                                  //     padding: const EdgeInsets.all(12),
                                  //     decoration: BoxDecoration(
                                  //       color: Colors.red.withOpacity(0.08),
                                  //       borderRadius: BorderRadius.circular(12),
                                  //     ),
                                  //     child: Row(
                                  //       crossAxisAlignment: CrossAxisAlignment.center,
                                  //       children: [
                                  //         const Icon(Icons.warning_amber_rounded, color: Colors.red),
                                  //         const SizedBox(width: 10),
                                  //         Expanded(
                                  //           child: Text(
                                  //             !profileModel.isProfileCompleted
                                  //                 ? 'Сначала заполните профиль, чтобы пользоваться всеми функциями'
                                  //                 : 'Вы ещё не подтвердили e-mail',
                                  //             style: const TextStyle(fontSize: 13),
                                  //           ),
                                  //         ),
                                  //         if (profileModel.isProfileCompleted && !profileModel.isEmailVerified)
                                  //           const ResendEmailButton(
                                  //             iconSize: 14,
                                  //             padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                  //             textStyle: TextStyle(
                                  //               fontSize: 11.5,
                                  //               fontWeight: FontWeight.w500,
                                  //               color: mainBlueColor,
                                  //             ),
                                  //           ),
                                  //       ],
                                  //     ),
                                  //   ),
                                  // ],

                                  const Text(
                                    'Профиль',
                                    style: TextStyle(
                                      fontSize: 25,
                                      fontFamily: 'Gilroy',
                                      fontWeight: FontWeight.bold,
                                      color: mainBlueColor,
                                    ),
                                  ),
                                  SizedBox(
                                    height: 23,
                                  ),
                                  if (profileLoaded && !profileModel.isProfileCompleted) ...[
                                    Container(
                                      margin: const EdgeInsets.only(bottom: 20),
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: Colors.red.withOpacity(0.08),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Row(
                                        crossAxisAlignment: CrossAxisAlignment.center,
                                        children: [
                                          const Icon(Icons.warning_amber_rounded, color: Colors.red),
                                          const SizedBox(width: 10),
                                          const Expanded(
                                            child: Text(
                                              'Сначала заполните профиль, чтобы пользоваться всеми функциями',
                                              style: TextStyle(fontSize: 13),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ] else if (profileLoaded && !profileModel.isEmailVerified) ...[
                                    Container(
                                      margin: const EdgeInsets.only(bottom: 20),
                                      padding: const EdgeInsets.all(16),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(18),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black12,
                                            blurRadius: 10,
                                            offset: Offset(0, 4),
                                          ),
                                        ],
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.center,
                                        children: [
                                          const Text(
                                            'Кажется, вы не завершили подтверждение почты.\nВы можете отправить письмо для подтверждения повторно.',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: Colors.black87,
                                              fontFamily: 'Inter',
                                            ),
                                            textAlign: TextAlign.center,
                                          ),
                                          const SizedBox(height: 16),
                                          Center(
                                            child: Material(
                                              elevation: 1.5,
                                              borderRadius: BorderRadius.circular(30),
                                              child: Container(
                                                height: 59,
                                                width: MediaQuery.of(context).size.width * 0.8,
                                                decoration: BoxDecoration(
                                                  color: Color(0xFF4CAF50),
                                                  borderRadius: BorderRadius.circular(30),
                                                ),
                                                child: Center(
                                                  child: Row(
                                                    mainAxisSize: MainAxisSize.min,
                                                    mainAxisAlignment: MainAxisAlignment.center,
                                                    children: const [
                                                      ResendEmailButton(
                                                        iconSize: 20,
                                                        padding: EdgeInsets.symmetric(horizontal: 0, vertical: 16),
                                                        textStyle: TextStyle(
                                                          fontSize: 17,
                                                          fontWeight: FontWeight.bold,
                                                          fontFamily: 'Gilroy',
                                                          color: Colors.white,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                // child: const Center(
                                                //   child: ResendEmailButton(
                                                //     iconSize: 20,
                                                //     padding: EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                                                //     textStyle: TextStyle(
                                                //       fontSize: 17,
                                                //       fontWeight: FontWeight.bold,
                                                //       fontFamily: 'Gilroy',
                                                //       color: Colors.white,
                                                //     ),
                                                //   ),
                                                // ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),

                                  ],
                                  const Text(
                                    'О себе',
                                    style: TextStyle(
                                      fontSize: 16.67,
                                      fontFamily: 'Gilroy',
                                      fontWeight: FontWeight.w600,
                                      color: Colors.black,
                                    ),
                                  ),
                                  SizedBox(height: 7),
                                  Text(
                                    profileModel.bio == '' ||
                                            profileModel.bio == null
                                        ? '...'
                                        : profileModel.bio!,
                                    style: TextStyle(
                                        fontFamily: 'Inter', fontSize: 12),
                                  ),
                                  const SizedBox(height: 12),
                                  buildInterestsGrid(
                                    profileModel.categories
                                        .map((e) => e.name)
                                        .toList(),
                                  ),
                                  const SizedBox(height: 32),
                                  Padding(
                                    padding: const EdgeInsets.only(left: 0),
                                    child: similiarUsersModel.length > 0
                                        ? GestureDetector(
                                            onTap: () {
                                              Navigator.push(
                                                  context,
                                                  MaterialPageRoute(
                                                      builder: (context) =>
                                                          SimilarUsersScreen(
                                                              isVerified:
                                                                  profileModel
                                                                      .isEmailVerified)));
                                            },
                                            child: Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.start,
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text(
                                                  'Похожие пользователи',
                                                  style: TextStyle(
                                                    fontSize: 16.67,
                                                    fontFamily: 'Gilroy',
                                                    fontWeight: FontWeight.w600,
                                                    color: Colors.black,
                                                  ),
                                                ),
                                                SizedBox(width: 5),
                                                Icon(
                                                  Icons.arrow_forward_ios,
                                                  size: 16,
                                                  color: Colors.black,
                                                ),
                                              ],
                                            ),
                                          )
                                        : Text(
                                            'Похожие пользователи',
                                            style: TextStyle(
                                              fontSize: 16.67,
                                              fontFamily: 'Gilroy',
                                              fontWeight: FontWeight.w600,
                                              color: Colors.black,
                                            ),
                                          ),
                                  ),
                                  const SizedBox(height: 11),
                                  Center(
                                    child: similiarUsersModel.isEmpty
                                        ? buildNoUsers(isAllCats: profileModel.categories.length >= CategoriesRepository().total)
                                        : SizedBox(
                                            width: MediaQuery.of(context)
                                                    .size
                                                    .width *
                                                0.9,
                                            child: Card(
                                              elevation: 1.2,
                                              shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          25)),
                                              color: Colors.white,
                                              child:
                                                  buildSimiliarUsers(context),
                                            ),
                                          ),
                                  ),
                                  SizedBox(height: 175),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Padding buildSimiliarUsers(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 8, left: 10, right: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: similiarUsersModel
            .take(4)
            .map((user) => GestureDetector(
                onTap: () {
                  Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (context) =>
                              PublicUserScreen(userId: user.id)));
                },
                child: buildAvatar(user.photoUrl, user.name ?? 'Неизвестный')))
            .toList(),
      ),
    );
  }

  Widget buildNoUsers({bool isAllCats = false}) {
    return SizedBox(
      //width: MediaQuery.of(context).size.width * 0.8,
      child: Card(
        shape: RoundedRectangleBorder(
          side: BorderSide(color: Colors.white70, width: 1),
          borderRadius: BorderRadius.circular(30),
        ),
        elevation: 1.2,
        color: Colors.white,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 20),
          child: Text(
            isAllCats
              ? 'Чтобы увидеть похожих пользователей, выберите только ключевые интересы.'
              : 'Здесь скоро появится список людей со схожими интересами',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontFamily: 'Gilroy',
                fontSize: 15,
                color: mainBlueColor,
                fontWeight: FontWeight.w500),
          ),
        ),
      ),
    );
  }

  // Avatar widget
  Widget buildAvatar(String? path, String name) {
    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: Column(
        children: [
          CircleAvatar(
            backgroundImage: path == null
                ? AssetImage('assets/images/image_profile.png')
                : NetworkImage(path),
            radius: 30,
          ),
          SizedBox(
            height: 8,
          ),
          Text(
            name,
            style: TextStyle(
                fontFamily: 'Gilroy', fontSize: 9, fontWeight: FontWeight.w400),
          )
        ],
      ),
    );
  }
}
