import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Iconos de línea portados del sprite SVG del mockup (viewBox 24, trazo 1.6, extremos redondeados)
/// más los propios del negocio de citas (calendario, tijera, chat…), dibujados con el mismo estilo.
enum AI {
  home('M3 11l9-8 9 8M5 10v10h14V10M10 20v-6h4v6'),
  cart('M3 4h2l2.4 11h10.2L20 7H6.2M9 20a1 1 0 100-2 1 1 0 000 2zm9 0a1 1 0 100-2 1 1 0 000 2z'),
  gem('M6 3h12l4 6-10 12L2 9l4-6zM2 9h20M9 3l-2 6 5 12 5-12-2-6'),
  users('M16 20v-1.500a4 4 0 00-4-4H7a4 4 0 00-4 4V20M9.500 11a3.500 3.500 0 100-7 3.500 3.500 0 000 7zM21 20v-1.500a4 4 0 00-3-3.900M15.500 4.200a3.500 3.500 0 010 6.600'),
  hammer('M13 3l8 8-3 3-8-8 3-3zM10 8l-7 7 4 4 7-7'),
  link('M10 14a4 4 0 005.700 0l3-3a4 4 0 00-5.700-5.700l-1 1M14 10a4 4 0 00-5.700 0l-3 3a4 4 0 005.700 5.700l1-1'),
  truck('M2 6h11v10H2zM13 10h4l4 3v3h-8M6 19a2 2 0 100-4 2 2 0 000 4zm11 0a2 2 0 100-4 2 2 0 000 4z'),
  badge('M5 4h14v16H5zM9 9a3 3 0 106 0 3 3 0 00-6 0zM8 17c.6-2 2-3 4-3s3.400 1 4 3'),
  file('M6 3h8l5 5v13H6zM14 3v5h5M9 13h7M9 17h7'),
  card('M3 6h18v12H3zM3 10h18M7 15h4'),
  chart('M4 20V4M4 20h16M8 16v-5M12 16V8M16 16v-3'),
  cog('M4 6h10M18 6h2M4 12h4M12 12h8M4 18h12M20 18h0M16 4v4M10 10v4M18 16v4'),
  search('M11 18a7 7 0 100-14 7 7 0 000 14zM21 21l-4.500-4.500'),
  bell('M6 16V11a6 6 0 1112 0v5l2 2H4zM10 20a2 2 0 004 0'),
  sun('M12 16a4 4 0 100-8 4 4 0 000 8zM12 2v2M12 20v2M4.200 4.200l1.400 1.400M18.400 18.400l1.400 1.400M2 12h2M20 12h2M4.200 19.800l1.400-1.400M18.400 5.600l1.400-1.400'),
  moon('M20 14.500A8 8 0 019.500 4 8 8 0 1020 14.500z'),
  wifi('M2 9a15 15 0 0120 0M5 12.500a10 10 0 0114 0M8.500 16a5 5 0 017 0M12 19.500h.01'),
  wifioff('M2 9a15 15 0 015-3M22 9a15 15 0 00-7-3.600M5 12.500a10 10 0 012.500-1.800M19 12.500a10 10 0 00-3-2M8.500 16a5 5 0 013-1.400M15.500 16a5 5 0 00-1.600-1.200M12 19.500h.01M3 3l18 18'),
  plus('M12 5v14M5 12h14'),
  check('M5 12.500l4.500 4.500L19 7.500'),
  close('M6 6l12 12M18 6L6 18'),
  chev('M9 5l7 7-7 7'),
  filter('M3 5h18l-7 8v6l-4-2v-4z'),
  scale('M12 3v17M7 20h10M5 7h14M5 7l-3 7h6zM19 7l-3 7h6z'),
  clock('M12 21a9 9 0 100-18 9 9 0 000 18zM12 7v5l3 2'),
  camera('M4 8h3l2-3h6l2 3h3v11H4zM12 17a4 4 0 100-8 4 4 0 000 8z'),
  qr('M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM14 14h2v2h-2zM18 14h2v6h-4M14 18v2'),
  printer('M7 9V3h10v6M7 17H4v-7h16v7h-3M7 14h10v7H7z'),
  download('M12 4v11M7 11l5 5 5-5M5 20h14'),
  edit('M4 20h4L19 9l-4-4L4 16zM13 7l4 4'),
  star('M12 3l2.700 5.600 6.100.9-4.400 4.300 1 6.100L12 17l-5.400 2.900 1-6.100L3.200 9.500l6.100-.9z'),
  tag('M3 3h8l10 10-8 8L3 11zM7.500 7.500h.01'),
  alert('M12 3l10 18H2zM12 10v5M12 18h.01'),
  refresh('M20 11a8 8 0 00-14-4L4 9M4 4v5h5M4 13a8 8 0 0014 4l2-2M20 20v-5h-5'),
  menu('M4 7h16M4 12h16M4 17h16'),
  shield('M12 3l8 3v6c0 5-3.500 8-8 9-4.500-1-8-4-8-9V6zM9 12l2 2 4-4'),
  grid('M4 4h7v7H4zM13 4h7v7h-7zM4 13h7v7H4zM13 13h7v7h-7z'),
  listIcon('M8 6h13M8 12h13M8 18h13M3.500 6h.01M3.500 12h.01M3.500 18h.01'),
  eye('M2 12s4-7 10-7 10 7 10 7-4 7-10 7S2 12 2 12zM12 15a3 3 0 100-6 3 3 0 000 6z'),
  lock('M6 11h12v9H6zM8 11V8a4 4 0 118 0v3'),
  box('M3 7l9-4 9 4v10l-9 4-9-4zM3 7l9 4 9-4M12 11v10'),
  cake('M4 20h16v-6H4zM4 14c2 0 2-2 4-2s2 2 4 2 2-2 4-2 2 2 4 2M12 8V5M12 4h.01'),
  dots('M5 12h.01M12 12h.01M19 12h.01'),
  arrowUp('M12 19V5M5 12l7-7 7 7'),
  arrowDown('M12 5v14M5 12l7 7 7-7'),
  ring('M12 21a6 6 0 100-12 6 6 0 000 12zM9 5l1.500 2h3L15 5l-1.500-2h-3z'),
  phone('M5 4h4l2 5-2.500 1.500a11 11 0 005 5L15 13l5 2v4a2 2 0 01-2 2A16 16 0 013 6a2 2 0 012-2z'),
  mail('M3 6h18v12H3zM3 7l9 7 9-7'),
  sync('M4 12a8 8 0 0113.500-5.800M20 12a8 8 0 01-13.500 5.800M17.500 3v4h-4M6.500 21v-4h4'),
  calendar('M4 6h16v14H4zM4 10h16M8 3v4M16 3v4M8 14h2M12 14h2M16 14h2M8 17h2M12 17h2'),
  scissors('M6 9a3 3 0 100-6 3 3 0 000 6zM6 21a3 3 0 100-6 3 3 0 000 6zM8.5 7.5L20 18M8.5 16.5L20 6'),
  chat('M4 20l1.3-4A8 8 0 1112 20a8 8 0 01-4-1.1zM9 9c0 2.5 2 5 5 5.5l1-1.2-1.7-.9-.8.6c-.9-.4-1.5-1.1-1.9-1.9l.6-.8-.9-1.7z'),
  cash('M3 7h18v10H3zM12 15a3 3 0 100-6 3 3 0 000 6zM6.5 10v4M17.5 10v4'),
  logout('M15 4h4v16h-4M10 8l-4 4 4 4M6 12h10'),
  userplus('M15 20v-1.5a4 4 0 00-4-4H7a4 4 0 00-4 4V20M9 11a3.5 3.5 0 100-7 3.5 3.5 0 000 7zM19 8v6M16 11h6'),
  spa('M12 20c-4 0-8-3-8-8 3 0 6 1.5 8 4 2-2.5 5-4 8-4 0 5-4 8-8 8zM12 16c-1.5-2-1.5-6 0-10 1.5 4 1.5 8 0 10z'),
  copy('M8 8h12v12H8zM4 16V4h12'),
  trash('M4 7h16M10 11v6M14 11v6M6 7l1 13h10l1-13M9 7V4h6v3'),
  sparkle('M12 3l1.8 5.2L19 10l-5.2 1.8L12 17l-1.8-5.2L5 10l5.2-1.8z'),
  chevleft('M15 5l-7 7 7 7'),
  chevdown('M5 9l7 7 7-7'),
  user('M12 12a4 4 0 100-8 4 4 0 000 8zM4 21a8 8 0 0116 0'),
  send('M4 12l16-8-6 16-2-7z'),
  repeat('M4 9a6 6 0 016-5h7M14 1l3 3-3 3M20 15a6 6 0 01-6 5H7M10 23l-3-3 3-3'),
  ban('M12 21a9 9 0 100-18 9 9 0 000 18zM5.6 5.6l12.8 12.8'),
  link2('M9 15l6-6M10 6l1-1a4.2 4.2 0 016 6l-1 1M14 18l-1 1a4.2 4.2 0 01-6-6l1-1'),
  store('M4 10v10h16V10M3 10l2-6h14l2 6zM3 10c0 1.7 1.3 3 3 3s3-1.3 3-3c0 1.7 1.3 3 3 3s3-1.3 3-3c0 1.7 1.3 3 3 3s3-1.3 3-3M10 20v-5h4v5');

  const AI(this.path);
  final String path;

  String get svg =>
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="#000" '
      'stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="$path"/></svg>';
}

class AIcon extends StatelessWidget {
  const AIcon(this.icon, {super.key, this.size = 20, this.color, this.semanticLabel});

  final AI icon;
  final double size;
  final Color? color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = color ?? DefaultTextStyle.of(context).style.color ?? const Color(0xFF221B12);
    return SvgPicture.string(
      icon.svg,
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(c, BlendMode.srcIn),
      semanticsLabel: semanticLabel,
      excludeFromSemantics: semanticLabel == null,
    );
  }
}
