import 'dart:ui';

import 'package:acti_mobile/configs/colors.dart';
import 'package:acti_mobile/configs/constants.dart';
import 'package:acti_mobile/configs/storage.dart';
import 'package:acti_mobile/configs/type_navigation.dart';
import 'package:acti_mobile/data/models/public_user_model.dart';
import 'package:acti_mobile/domain/bloc/profile/profile_bloc.dart';
import 'package:acti_mobile/presentation/screens/chats/chat_detail/chat_detail_screen.dart';
import 'package:acti_mobile/presentation/screens/chats/chat_main/chat_main_screen.dart';
import 'package:acti_mobile/presentation/screens/maps/map/map_screen.dart';
import 'package:acti_mobile/presentation/screens/maps/map/widgets/custom_nav_bar.dart';
import 'package:acti_mobile/presentation/widgets/blurred.dart';
import 'package:acti_mobile/presentation/widgets/popup_event_buttons.dart';
import 'package:acti_mobile/presentation/screens/profile/my_events/widget/my_events_card.dart';
import 'package:acti_mobile/presentation/widgets/build_interest_chip.dart';
import 'package:acti_mobile/presentation/widgets/gradient_text.dart';
import 'package:acti_mobile/presentation/widgets/loader_widget.dart';
import 'package:acti_mobile/presentation/widgets/send_message_bar_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'dart:async';

class PublicUserScreen extends StatefulWidget {
  final String userId;
  final bool fromChat;

  const PublicUserScreen({super.key, required this.userId, this.fromChat = false,});

  @override
  State<PublicUserScreen> createState() => _PublicUserScreenState();
}

class _PublicUserScreenState extends State<PublicUserScreen> {
  bool isLoading = false;
  /// true - если Я заблокировал этого пользователя
  bool iBlockedUser = false;
  bool isUserLoaded = false;

  /// true - если этот пользователь заблокировал Меня
  bool userBlockedMe = false;
  late PublicUserModel publicUserModel;
  
  bool isVerified = true;

  @override
  void initState() {
    initialize();
    super.initState();
  }

  initialize() async {
    setState(() {
      isLoading = true;
    });
    final storage = SecureStorageService();
    final verified = await storage.isUserVerified();
    if (verified != true) {
      setState(() {
        isVerified = false;
      });
    }
    context
        .read<ProfileBloc>()
        .add(ProfileGetPublicUserEvent(userId: widget.userId));
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
  listeners: [
        // A) Если при GET_PUBLIC прилетел chatId — сразу навигация
    BlocListener<ProfileBloc, ProfileState>(
      listenWhen: (prev, curr) =>
        curr is ProfileGotPublicUserState
        && (curr.publicUserModel.chatId?.isNotEmpty ?? false),
      listener: (ctx, state) {
        final m = (state as ProfileGotPublicUserState).publicUserModel;
        Navigator.push(context, MaterialPageRoute(
          builder: (_) => ChatDetailScreen(
            isPrivateChats: true,
            interlocutorChatId: m.chatId!,
            interlocutorUserId: widget.userId,
            interlocutorAvatar: m.photoUrl  ?? '',
            interlocutorName:   m.name      ?? 'Неизвестный',
          ),
        ));
      },
    ),

    // B) Если только что создали чат — сохраняем chatId и уходим в чат
        BlocListener<ProfileBloc, ProfileState>(
      listenWhen: (prev, curr) => curr is ProfileChatCreatedState,
      listener: (ctx, state) {
        final chatId = (state as ProfileChatCreatedState).chatInfo.chatId;
        setState(() {
          publicUserModel = publicUserModel.copyWith(chatId: chatId);
          isLoading = false;
          isUserLoaded = true;
        });

        Navigator.push(context, MaterialPageRoute(
          builder: (_) => ChatDetailScreen(
            isPrivateChats:     true,
            interlocutorChatId: chatId,
            interlocutorUserId: widget.userId,
            interlocutorAvatar: publicUserModel.photoUrl ?? '',
            interlocutorName:   publicUserModel.name     ?? 'Неизвестный',
          ),
        ));
      },
    ),


    // C) Только когда прилетел GET_PUBLIC *без* chatId или ошибка
    BlocListener<ProfileBloc, ProfileState>(
      listenWhen: (prev, curr) {
        if (curr is ProfileGotPublicUserErrorState) return true;
        if (curr is ProfileGotPublicUserState) {
          return (curr.publicUserModel.chatId ?? '').isEmpty;
        }
        return false;
      },
      listener: (ctx, state) {
        if (state is ProfileGotPublicUserState) {
          setState(() {
            isLoading       = false;
            publicUserModel = state.publicUserModel;
            userBlockedMe   = state.publicUserModel.isBlockedByUser ?? false;
            iBlockedUser    = state.isBlocked ?? false;
            isUserLoaded    = true;
          });
        } else if (state is ProfileGotPublicUserErrorState) {
          setState(() => isLoading = false);
          ScaffoldMessenger.of(ctx).showSnackBar(
            SnackBar(content: Text(state.message)),
          );
          Navigator.pop(ctx);
        }
      },
    ),
  ],
    child: Scaffold(
      backgroundColor: Colors.white,
      extendBody: true,
      body: SafeArea(
        top: false,
        bottom: isGestureNavigation(context) ?? false,
        child: (isLoading || !isUserLoaded)
          ? LoaderWidget()
              : Stack(
                  children: [
                    Positioned.fill(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Stack(
                            children: [
                              publicUserModel.photoUrl?.isNotEmpty == true
                                  ? Image.network(publicUserModel.photoUrl!,
                                      width: double.infinity,
                                      height: 350,
                                      fit: BoxFit.cover,
                                      loadingBuilder: (BuildContext context,
                                          Widget child,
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
                                left: 10,
                                child: IconButton(
                                  icon: SvgPicture.asset(
                                      'assets/icons/icon_back_white.svg'),
                                  onPressed: () {
                                    Navigator.pop(context);
                                  },
                                ),
                              ),
                              // Positioned(
                              //   top: 77,
                              //   right: 60,
                              //   child: Icon(Icons.notifications_none_outlined,
                              //       color: Colors.white),
                              // ),
                              Positioned(
                                top: 48,
                                right: 10,
                                child: PopUpPublicUserButtons(
                                  isBlocked: iBlockedUser,
                                  userId: widget.userId,
                                  blockFunction: () async {
                                    if (iBlockedUser) {
                                      context.read<ProfileBloc>().add(
                                          ProfileUnblockUserEvent(
                                              userId: widget.userId,
                                              isBlocked: true),
                                      );
                                      setState(() => iBlockedUser = false);
                                    } else {
                                      context.read<ProfileBloc>().add(
                                          ProfileBlockUserEvent(
                                              userId: widget.userId));
                                      setState(() {
                                        //isLoading = true;
                                        iBlockedUser = true;
                                      });
                                    }
                                  },
                                  userName:
                                      publicUserModel.name ?? 'Неизвестный',
                                ),
                              ),
                              Positioned(
                                bottom: 0,
                                left: 0,
                                right: 0,
                                child: ClipRRect(
                                  child: Container(
                                    height: 120,
                                    padding: const EdgeInsets.only(
                                        left: 20, right: 20, top: 10),
                                    // decoration: BoxDecoration(
                                    //   color: Colors.grey.withOpacity(
                                    //       0.3), // Тёмный полупрозрачный фон
                                    // ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          publicUserModel.surname != null &&
                                                  publicUserModel.surname != ""
                                              ? '${capitalize(publicUserModel.surname!)} ${capitalize(publicUserModel.name!)}'
                                              : capitalize(
                                                  publicUserModel.name ??
                                                      "Неизвестный"),
                                          style: TextStyle(
                                            fontFamily: 'Inter',
                                            fontSize: 32,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.white,
                                          ),
                                        ),
                                        SizedBox(height: 4),
                                        Text(
                                          capitalize(publicUserModel.status ??
                                              'Offline'),
                                          style: TextStyle(
                                            fontSize: 20,
                                            fontFamily: 'Inter',
                                            fontWeight: FontWeight.w700,
                                            color:
                                                Colors.white.withOpacity(0.5),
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
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 25, vertical: 5),
                                decoration: const BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.vertical(
                                      top: Radius.circular(25)),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Профиль',
                                      style: TextStyle(
                                        fontSize: 25,
                                        fontFamily: 'Gilroy',
                                        fontWeight: FontWeight.bold,
                                        color: mainBlueColor,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    const Text(
                                      'О себе',
                                      style: TextStyle(
                                        fontSize: 16.67,
                                        fontFamily: 'Gilroy',
                                        fontWeight: FontWeight.w600,
                                        color: Colors.black,
                                      ),
                                    ),
                                    Text(
                                      publicUserModel.bio?.isNotEmpty == true
                                          ? publicUserModel.bio!
                                          : '...',
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 12,
                                      ),
                                    ),
                                    const SizedBox(height: 15),

                                    // Интересы
                                    buildInterestsGrid(
                                      publicUserModel.categories
                                          .map((e) => e.name)
                                          .toList(),
                                    ),

                                    const SizedBox(height: 25),

                                    // Заголовок и рейтинг
                                    Row(
                                      children: [
                                        Text(
                                          'События ${publicUserModel.name}',
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w700,
                                            fontFamily: 'Gilroy',
                                          ),
                                        ),
                                        const SizedBox(width: 7),
                                        SvgPicture.asset(
                                            'assets/icons/icon_star.svg'),
                                        const SizedBox(width: 3),
                                        GradientText(
                                          publicUserModel.rating != null
                                              ? publicUserModel.rating
                                                  .toString()
                                              : '0',
                                          gradient: LinearGradient(
                                            colors: [
                                              Color.fromRGBO(23, 132, 255, 1),
                                              Color.fromRGBO(42, 244, 72, 1),
                                            ],
                                          ),
                                          style: TextStyle(
                                            fontFamily: 'Inter',
                                            fontSize: 16,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),

                                    const SizedBox(height: 15),

                                    // Карточки событий
                                    Column(
                                      children: publicUserModel
                                                  .organizedEvents !=
                                              null
                                          ? publicUserModel.organizedEvents!
                                              .map((event) => MyCardEventWidget(
                                                    isCompletedEvent: false,
                                                    organizedEvent: event,
                                                    isPublicUser: true,
                                                  ))
                                              .toList()
                                          : [],
                                    ),
                                    //SizedBox(height:publicUserModel.organizedEvents?.length == 1? 200:0),
                                    SizedBox(height: 100),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        padding: EdgeInsets.only(bottom: 20),
                        child: Container(
                          decoration: BoxDecoration(color: Colors.transparent),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              userBlockedMe || !isVerified || iBlockedUser
                                  ? Material(
                                      elevation: 1.2,
                                      borderRadius: BorderRadius.circular(25),
                                      child: Container(
                                        padding: EdgeInsets.symmetric(
                                            horizontal: 5, vertical: 5),
                                        height: 59,
                                        width:
                                            MediaQuery.of(context).size.width *
                                                0.8,
                                        decoration: BoxDecoration(
                                          color: Color.fromARGB(
                                              255, 235, 235, 235),
                                          borderRadius:
                                              BorderRadius.circular(25),
                                        ),
                                        child: Center(
                                          child: Text(
                                            !isVerified
                                                ? "Подтвердите почту, чтобы ему написать"
                                                : iBlockedUser
                                                    ? "Вы заблокировали этого пользователя. Разблокируйте, чтобы написать"
                                                    : userBlockedMe
                                                        ? "Этот пользователь заблокировал вас, вы не можете написать"
                                                        : "",
                                            textAlign: TextAlign.center,
                                            maxLines: 2,
                                            style: TextStyle(
                                                color: Color.fromARGB(
                                                    255, 161, 161, 161),
                                                fontFamily: 'Gilroy',
                                                fontSize: 12,
                                                fontWeight: FontWeight.w500),
                                          ),
                                        ),
                                      ),
                                    )
                                  : isUserLoaded
                                    ? SendMessageBarWidget(
                                        function: () {
                                          setState(() => isLoading = true);
                                          debugPrint('💬 [SendMessageBar] tapped; fromChat=${widget.fromChat}; current chatId=${publicUserModel.chatId}');
                                          context.read<ProfileBloc>().add(
                                            ProfileCreatePrivateChatEvent(userId: widget.userId),
                                          );
                                        },
                                      )
                                    : SizedBox.shrink(),
                                  // : isUserLoaded
                                  //   ? SendMessageBarWidget(function: () async {
                                  //     // if (widget.fromChat) {
                                  //     //   Navigator.pop(context); // вернуться в чат
                                  //     //   return;
                                  //     // }
                                  //     if (widget.fromChat) {
                                  //       Navigator.of(context).popUntil((route) => route.isFirst);

                                  //       Future.delayed(Duration(milliseconds: 300), () {
                                  //         final chatId = publicUserModel.chatId ?? '';
                                  //         final avatar = publicUserModel.photoUrl ?? '';
                                  //         final name = publicUserModel.name ?? 'Неизвестный';

                                  //         if (chatId.isNotEmpty) {
                                  //           Navigator.push(
                                  //             context,
                                  //             MaterialPageRoute(
                                  //               builder: (_) => ChatDetailScreen(
                                  //                 isPrivateChats: true,
                                  //                 trailingText: '',
                                  //                 interlocutorAvatar: avatar,
                                  //                 interlocutorName: name,
                                  //                 interlocutorChatId: chatId,
                                  //                 interlocutorUserId: widget.userId,
                                  //               ),
                                  //             ),
                                  //           );
                                  //         } else {
                                  //           // Создать чат, если его ещё нет
                                  //           context.read<ProfileBloc>().add(ProfileCreatePrivateChatEvent(userId: widget.userId));
                                  //         }
                                  //       });

                                  //       return;
                                  //     }

                                  //     // … внутри SendMessageBarWidget:
                                  //     final chatId = publicUserModel.chatId;
                                  //     if (chatId?.isNotEmpty == true) {
                                  //       Navigator.push(
                                  //         context,
                                  //         MaterialPageRoute(
                                  //           builder: (_) => ChatDetailScreen(
                                  //             isPrivateChats: true,
                                  //             trailingText: '',
                                  //             interlocutorAvatar: publicUserModel.photoUrl  ?? '',
                                  //             interlocutorName:   publicUserModel.name      ?? 'Неизвестный',
                                  //             interlocutorChatId: chatId!,
                                  //             interlocutorUserId: widget.userId,
                                  //           ),
                                  //         ),
                                  //       );
                                  //     } else {
                                  //       setState(() => isLoading = true);
                                  //       late final StreamSubscription subscription;
                                  //       subscription = context.read<ProfileBloc>().stream.listen((state) {
                                  //         debugPrint('🔔 ProfileBloc state in listener → $state');
                                  //         if (state is ProfileGotPublicUserState
                                  //             && state.publicUserModel.chatId?.isNotEmpty == true) {
                                  //               debugPrint('🔔 incoming chatId → ${state.publicUserModel.chatId}');
                                  //           Navigator.push(
                                  //             context,
                                  //             MaterialPageRoute(
                                  //               builder: (_) => ChatDetailScreen(
                                  //                 isPrivateChats: true,
                                  //                 trailingText: '',
                                  //                 interlocutorAvatar: state.publicUserModel.photoUrl ?? '',
                                  //                 interlocutorName:   state.publicUserModel.name     ?? 'Неизвестный',
                                  //                 interlocutorChatId: state.publicUserModel.chatId!,
                                  //                 interlocutorUserId: widget.userId,
                                  //               ),
                                  //             ),
                                  //           );
                                  //           subscription.cancel();
                                  //         }
                                  //       });
                                  //       context.read<ProfileBloc>().add(ProfileCreatePrivateChatEvent(userId: widget.userId));
                                  //     }

                                  //     debugPrint('🔍 publicUserModel.chatId before create → ${publicUserModel.chatId}');
                                  //   })
                                  //   : SizedBox.shrink(),

                                  // SizedBox(height: 15),
                              // CustomNavBarWidget(
                              //     selectedIndex: 4,
                              //     onTabSelected: (index) {
                              //       if (index == 0) {
                              //         Navigator.push(
                              //             context,
                              //             MaterialPageRoute(
                              //                 builder: (context) => MapScreen(
                              //                       selectedScreenIndex: 0,
                              //                     )));
                              //       }
                              //       if (index == 2) {
                              //         Navigator.push(
                              //             context,
                              //             MaterialPageRoute(
                              //                 builder: (context) => MapScreen(
                              //                       selectedScreenIndex: 2,
                              //                     )));
                              //       }
                              //       if (index == 3) {
                              //         Navigator.pop(context);
                              //       }
                              //     }),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class BlockedInfoWidget extends StatelessWidget {
  const BlockedInfoWidget({
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {},
      child: Material(
        elevation: 1.2,
        borderRadius: BorderRadius.circular(25),
        child: Container(
            width: MediaQuery.of(context).size.width * 0.8,
            decoration: BoxDecoration(
              color: Color.fromRGBO(235, 235, 235, 1),
              borderRadius: BorderRadius.circular(25),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 15),
              child: Text(
                'Данный пользователь вас заблокировал, вы не можете ему написать.',
                style: TextStyle(
                    color: Color.fromRGBO(161, 161, 161, 1),
                    fontFamily: 'Gilroy',
                    fontSize: 12,
                    fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
            )),
      ),
    );
  }
}
