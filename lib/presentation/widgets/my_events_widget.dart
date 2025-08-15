import 'package:acti_mobile/configs/colors.dart';
import 'package:acti_mobile/presentation/screens/profile/my_events/get/my_events_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:acti_mobile/domain/bloc/profile/profile_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:acti_mobile/configs/globals.dart';


class MyEventsWidget extends StatelessWidget {
  final VoidCallback? onTap;

  const MyEventsWidget({Key? key, this.onTap}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {
        // Если передан callback — просто переключаем вкладку и выходим
        if (onTap != null) {
          onTap!();
          return;
        }

        // Иначе открываем свой экран событий
        if (!isMyEventsScreenOpen) {
          isMyEventsScreenOpen = true;
          context.read<ProfileBloc>().add(ProfileGetListEventsEvent());
          Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const MyEventsScreen()))
            .then((_) => isMyEventsScreenOpen = false);
        }
      },
      child: Material(
        elevation: 1.2,
        borderRadius: BorderRadius.circular(30),
        child: Container(
          height: 59,
          width: MediaQuery.of(context).size.width * 0.8,
          decoration: BoxDecoration(
            color: mainBlueColor,
            borderRadius: BorderRadius.circular(30),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SvgPicture.asset('assets/icons/icon_event_bar.svg'),
              const SizedBox(width: 10),
              const Text(
                'Мои события',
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


// class MyEventsWidget extends StatelessWidget {
//   final VoidCallback? onTap;

//   const MyEventsWidget({
//     super.key,
//     this.onTap,
//   });

//   @override
//   Widget build(BuildContext context) {
//     return InkWell(
//       onTap: () {
//         if (onTap != null) {
//           onTap!();

//               // Проверка на уже открытый экран
//           if (!isMyEventsScreenOpen) {
//             isMyEventsScreenOpen = true;

//             // ✅ Сначала загружаем события
//             context.read<ProfileBloc>().add(ProfileGetListEventsEvent());

//             // ✅ Потом открываем экран
//             Navigator.push(
//               context,
//               MaterialPageRoute(
//                 builder: (_) => const MyEventsScreen(),
//               ),
//             ).then((_) {
//               isMyEventsScreenOpen = false;
//             });

//             // // Загружаем события
//             // context.read<ProfileBloc>().add(ProfileGetListEventsEvent());
//           }

//           // // Обновляем состояние при переходе
//           // context.read<ProfileBloc>().add(ProfileGetListEventsEvent());
//         }
//       },
//       child: Material(
//         elevation: 1.2,
//         borderRadius: BorderRadius.circular(30),
//         child: Container(
//           height: 59,
//           width: MediaQuery.of(context).size.width * 0.8,
//           decoration: BoxDecoration(
//             color: mainBlueColor,
//             borderRadius: BorderRadius.circular(30),
//           ),
//           child: Row(
//             mainAxisAlignment: MainAxisAlignment.center,
//             children: [
//               SvgPicture.asset('assets/icons/icon_event_bar.svg'),
//               SizedBox(
//                 width: 10,
//               ),
//               Text(
//                 'Мои события',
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
