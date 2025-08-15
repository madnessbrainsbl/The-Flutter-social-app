import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:acti_mobile/configs/function.dart'; // для showAlertOKDialog
import 'package:acti_mobile/presentation/screens/profile/update_profile/update_profile_screen.dart';
import 'package:acti_mobile/domain/bloc/profile/profile_bloc.dart';
import 'package:acti_mobile/data/models/profile_model.dart';
import 'package:acti_mobile/presentation/screens/profile/my_events/create/create_event_screen.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:acti_mobile/configs/colors.dart';

class ActivityBarWidget extends StatelessWidget {
  const ActivityBarWidget({
    super.key,
    required this.isVerified,
    required this.isProfileCompleted,
  });

  final bool isVerified;
  final bool isProfileCompleted;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {
        // 1) Если профиль не заполнен
        if (!isProfileCompleted) {
          showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              content: const Text(
                'Заполните профиль, чтобы участвовать в событиях',
                style: TextStyle(fontSize: 16),
                textAlign: TextAlign.center,
              ),
              actionsAlignment: MainAxisAlignment.center,
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Позже'),
                ),
                TextButton(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    // Навигация в профиль
                    final profileState = context.read<ProfileBloc>().state;
                    if (profileState is ProfileGotState) {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => UpdateProfileScreen(
                            profileModel: profileState.profileModel,
                          ),
                        ),
                      );
                    } else {
                      context.read<ProfileBloc>().add(ProfileGetEvent());
                    }
                  },
                  child: const Text('Профиль'),
                ),
              ],
            ),
          );
          return;
        }

        // 2) Если профиль заполнен, но почта не подтверждена
        if (!isVerified) {
          showAlertOKDialog(
            context,
            null,
            isTitled: true,
            title: 'Подтвердите почту',
          );
          return;
        }

        // 3) Всё ок — открываем создание события
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => const CreateEventScreen(
              organizedEventModel: null,
            ),
          ),
        );
      },

      child: Material(
        elevation: 1.2,
        borderRadius: BorderRadius.circular(30),
        child: Container(
          height: 59,
          width: MediaQuery.of(context).size.width * 0.8,
          decoration: BoxDecoration(
            color: Color.fromRGBO(98, 207, 102, 1),
            borderRadius: BorderRadius.circular(30),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SvgPicture.asset('assets/icons/icon_add.svg'),
              const SizedBox(width: 10),
              const Text(
                'Создать активность',
                style: TextStyle(
                  color: Colors.white,
                  fontFamily: 'Gilroy',
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              )
            ],
          ),
        ),
      ),
    );
  }
}
// import 'package:acti_mobile/configs/function.dart';
// import 'package:acti_mobile/presentation/screens/profile/my_events/create/create_event_screen.dart';
// import 'package:flutter/material.dart';
// import 'package:flutter_svg/flutter_svg.dart';

// class ActivityBarWidget extends StatelessWidget {
//   const ActivityBarWidget({
//     super.key,
//     required this.isVerified,
//     required this.isProfileCompleted,
//   });

//   final bool isVerified;
//   final bool isProfileCompleted;

//   @override
//   Widget build(BuildContext context) {
//     return InkWell(
//       onTap: () {
//         isVerified
//             ? Navigator.push(
//                 context,
//                 MaterialPageRoute(
//                     builder: (context) => CreateEventScreen(
//                           organizedEventModel: null,
//                         )))
//             : showAlertOKDialog(context, null,
//                 isTitled: true, title: 'Подтвердите почту');
//       },
//       child: Material(
//         elevation: 1.2,
//         borderRadius: BorderRadius.circular(30),
//         child: Container(
//           height: 59,
//           width: MediaQuery.of(context).size.width * 0.8,
//           decoration: BoxDecoration(
//             color: Color.fromRGBO(98, 207, 102, 1),
//             borderRadius: BorderRadius.circular(30),
//           ),
//           child: Row(
//             mainAxisAlignment: MainAxisAlignment.center,
//             children: [
//               SvgPicture.asset('assets/icons/icon_add.svg'),
//               SizedBox(
//                 width: 10,
//               ),
//               Text(
//                 'Создать активность',
//                 style: TextStyle(
//                     color: Colors.white,
//                     fontFamily: 'Gilroy',
//                     fontSize: 17,
//                     fontWeight: FontWeight.bold),
//               )
//             ],
//           ),
//         ),
//       ),
//     );
//   }
// }
