import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../../core/api/mobile_api.dart';
import '../../../../core/widgets/display/audio_progress_bar.dart';
import '../../../../core/widgets/display/image_fade.dart';
import '../../models/chat_media_models.dart';
import '../../models/chat_models.dart';
import '../../state/chat_audio_playback_controller.dart';
import '../chat_media_viewer.dart';
import 'chat_order_freeze_request_card.dart';
import '../../../material_link/presentation/material_link_request_card.dart';
import 'chat_inventory_transfer_request_card.dart';

part 'chat_message_bubble_declarations_part_01.dart';
part 'chat_message_bubble_declarations_part_02.dart';
part 'chat_message_bubble_actions.dart';
