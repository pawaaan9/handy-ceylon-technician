import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:handy_core/handy_core.dart';

import 'src/gate.dart';
import 'src/links.dart';

void main() => runHandyApp(kind: AppKind.technician, welcome: welcome, home: (_) => const Gate(), pageFor: technicianPage);

Widget welcome(BuildContext context) => WelcomeScreen(
      start: context.t('Good work,'),
      end: context.t('close to home.'),
      body: context.t('Get verified once and receive requests in the districts you choose.'),
      picture: SvgPicture.asset('packages/handy_core/assets/images/tea-hills.svg', fit: BoxFit.fitWidth),
    );
