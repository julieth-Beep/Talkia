import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../auth/login_view.dart';
import '../auth/welcome_view.dart'; // IMPORTAMOS LA NUEVA VISTA

class OnboardingView extends StatefulWidget {
  const OnboardingView({super.key});

  @override
  State<OnboardingView> createState() => _OnboardingViewState();
}

class _OnboardingViewState extends State<OnboardingView>
    with SingleTickerProviderStateMixin {
  final PageController _pageController = PageController();
  late final AnimationController _floatCtrl;
  int _paginaActual = 0;

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;

  Color get _scaffoldBg => Colors.white; 
      
  Color get _onSurface =>
      _isDark ? const Color(0xFFE6E1E9) : const Color(0xFF0F172A);
  Color get _onSurfaceVariant =>
      _isDark ? const Color(0xFFA1A1AA) : const Color(0xFF6B6B76);

  static const _accentA = Color(0xFF4F46E5);
  static const _accentB = Color(0xFF8B5CF6);

  //  SLIDES  
  static const _slides = <_SlideData>[
    _SlideData(
      imagen: 'https://cdn.cosmos.so/f69f3d99-d097-4b12-a60e-160a034fcb55?format=webp',
      icono: Icons.public_rounded,
      titulo: '¡Bienvenido a Talkia!',
      descripcion:
          'Conecta con cualquier persona del mundo, sin importar el idioma que hable.',
      gradiente: [_accentA, _accentB],
      esPrimera: true,
    ),
    _SlideData(
      imagen: 'https://cdn.cosmos.so/f5b04e9c-0cc9-4b1a-b214-2b9da5c5c239?format=webp',
      icono: Icons.translate_rounded,
      titulo: 'Traducción invisible',
      descripcion:
          'Escribe en español y tu contacto lo lee en chino. La traducción ocurre sola, sin romper la conversación.',
      gradiente: [Color(0xFF8B5CF6), Color(0xFFD946EF)],
      esSegunda: true, 
    ),
    _SlideData(
      imagen: 'https://cdn.cosmos.so/01a07736-c70c-735a-89bc-751b16e8496c?format=webp',
      icono: Icons.videocam_rounded,
      titulo: 'Videollamadas con subtítulos',
      descripcion:
          'Habla y escucha en tu idioma: los subtítulos aparecen automáticamente durante la llamada.',
      gradiente: [Color(0xFF06B6D4), Color(0xFF3B82F6)],
      esTercera: true,
    ),
    _SlideData(
      imagen: 'https://cdn.cosmos.so/59880934-96ee-4f26-892a-858329932c78?format=webp',
      icono: Icons.graphic_eq_rounded,
      titulo: 'Audios que se entienden',
      descripcion:
          'Envía notas de voz y transcríbelas o tradúcelas a texto con un toque.',
      gradiente: [Color(0xFFF97316), Color(0xFFEC4899)],
      esCuarta: true,
    ),
    _SlideData(
      imagen: 'https://cdn.cosmos.so/e4d6b326-7f7f-432e-bd46-cd7a58cc1fd9?format=webp',
      icono: Icons.rocket_launch_rounded,
      titulo: '¿Listo para empezar?',
      descripcion:
          'Crea tu cuenta y habla hoy con quien quieras, en cualquier idioma.',
      gradiente: [_accentA, Color(0xFF06B6D4)],
      esUltima: true,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _floatCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _floatCtrl.dispose();
    _pageController.dispose();
    super.dispose();
  }

  void _siguiente() {
    if (_paginaActual < _slides.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _irALogin() => Navigator.pushReplacement(
        context, MaterialPageRoute(builder: (_) => const LoginView()));

  // ⚠️ DESTINO A WelcomeView
  void _irARegistro() => Navigator.pushReplacement(
        context, MaterialPageRoute(builder: (_) => const WelcomeView()));

  @override
  Widget build(BuildContext context) {
    final esUltima = _paginaActual == _slides.length - 1;
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth > 800;

    return Scaffold(
      backgroundColor: _scaffoldBg,
      extendBodyBehindAppBar: true, 
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        actions: [
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.only(right: 8.0),
              child: esUltima
                  ? const SizedBox()
                  : TextButton(
                      onPressed: _irARegistro, // <-- AQUÍ REDIRIGE A WELCOME
                      child: Text(
                        'Saltar',
                        style: TextStyle(
                          color: _onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                          fontSize: isDesktop ? 18 : 14,
                        ),
                      ),
                    ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            bottom: 0,
            child: PageView.builder(
              controller: _pageController,
              itemCount: _slides.length,
              onPageChanged: (i) => setState(() => _paginaActual = i),
              itemBuilder: (context, index) =>
                  _buildSlide(index, _slides[index], isDesktop),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _buildBottomBar(esUltima, isDesktop),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════
  //  SLIDE
  // ═══════════════════════════════════════════════════════
  Widget _buildSlide(int index, _SlideData slide, bool isDesktop) {
    // 1. DISEÑO DEL PRIMER SLIDE
    if (slide.esPrimera) {
      return Column(
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: isDesktop ? 80 : 24),
            child: Column(
              children: [
                SizedBox(height: isDesktop ? 150 : 130), 
                Text(
                  slide.titulo,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.montserrat(
                    fontSize: isDesktop ? 48 : 32,
                    fontWeight: FontWeight.w900, 
                    color: const Color(0xFF0F172A), 
                    height: 1.1,
                    letterSpacing: -1.2, 
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  slide.descripcion,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: isDesktop ? 20 : 15,
                    color: _onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
          Expanded(
            child: Image.network(
              slide.imagen,
              fit: BoxFit.cover, 
              filterQuality: FilterQuality.high, 
              width: double.infinity,
              loadingBuilder: (context, child, progress) {
                if (progress == null) return child;
                return const Center(child: CircularProgressIndicator());
              },
              errorBuilder: (context, error, stackTrace) => Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: slide.gradiente,
                  ),
                ),
                child: Icon(slide.icono,
                    size: 100, color: Colors.white.withValues(alpha: 0.9)),
              ),
            ),
          ),
        ],
      );
    }

    // 2, 3, 4, 5: DISEÑOS CON CURVAS
    Widget curvedImage;
    if (slide.esSegunda || slide.esTercera) {
      curvedImage = ClipPath(
        clipper: _CurvedBottomClipper(),
        child: Image.network(
          slide.imagen,
          width: double.infinity,
          height: double.infinity,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.high,
          errorBuilder: (context, error, stackTrace) => Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: slide.gradiente,
              ),
            ),
            child: Icon(slide.icono, size: 100, color: Colors.white.withValues(alpha: 0.9)),
          ),
        ),
      );
    } else if (slide.esCuarta) {
      curvedImage = ClipPath(
        clipper: _DiagonalTopClipper(),
        child: Image.network(
          slide.imagen,
          width: double.infinity,
          height: double.infinity,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.high,
          errorBuilder: (context, error, stackTrace) => Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: slide.gradiente,
              ),
            ),
            child: Icon(slide.icono, size: 100, color: Colors.white.withValues(alpha: 0.9)),
          ),
        ),
      );
    } else {
      curvedImage = ClipPath(
        clipper: _WaveBottomClipper(), 
        child: Image.network(
          slide.imagen,
          width: double.infinity,
          height: double.infinity,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.high,
          errorBuilder: (context, error, stackTrace) => Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: slide.gradiente,
              ),
            ),
            child: Icon(slide.icono, size: 100, color: Colors.white.withValues(alpha: 0.9)),
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        return AnimatedBuilder(
          animation: _pageController,
          builder: (context, _) {
            double delta = 0;
            if (_pageController.hasClients) {
              delta = (_pageController.page ?? 0.0) - index;
            }
            final d = delta.clamp(-1.0, 1.0);

            final bottomMargin = isDesktop ? 220.0 : 180.0;

            return Column(
              children: [
                Expanded(
                  child: Transform.translate(
                    offset: Offset(d * 70, 0),
                    child: Opacity(
                      opacity: (1 - d.abs() * 0.45).clamp(0.0, 1.0),
                      child: curvedImage,
                    ),
                  ),
                ),
                
                Padding(
                  padding: EdgeInsets.only(
                    left: isDesktop ? 80 : 24, 
                    right: isDesktop ? 80 : 24, 
                    bottom: bottomMargin, 
                    top: 30
                  ), 
                  child: Transform.translate(
                    offset: Offset(d * 24, 0),
                    child: Column(
                      children: [
                        Text(
                          slide.titulo,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.montserrat( 
                            fontSize: isDesktop ? 36 : 28, 
                            fontWeight: FontWeight.w900,
                            color: const Color(0xFF0F172A),
                            letterSpacing: -1.0,
                            height: 1.1,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          slide.descripcion,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: isDesktop ? 18 : 15,
                            color: _onSurfaceVariant,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ═══════════════════════════════════════════════════════
  //  BARRA INFERIOR
  // ═══════════════════════════════════════════════════════
  Widget _buildBottomBar(bool esUltima, bool isDesktop) {
    return SafeArea(
      top: false,
      child: Container(
        padding: EdgeInsets.fromLTRB(isDesktop ? 80 : 28, 0, isDesktop ? 80 : 28, 20), 
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                _slides.length,
                (i) => AnimatedContainer(
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeOut,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: _paginaActual == i ? 22 : 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: _paginaActual == i
                        ? _accentA
                        : _accentA.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 22),
            if (!esUltima) ...[
              _PrimaryPill(
                label: 'Continuar',
                gradient: const [_accentA, _accentB],
                onTap: _siguiente,
                isDesktop: isDesktop,
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '¿Ya tienes cuenta? ',
                    style: TextStyle(
                      color: _isDark ? Colors.white : Colors.black87, 
                      fontSize: isDesktop ? 16 : 14,
                      shadows: [
                        Shadow(
                          color: Colors.black.withValues(alpha: 0.5),
                          blurRadius: 4,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: _irALogin,
                    child: Text(
                      'Inicia sesión',
                      style: TextStyle(
                        color: _accentA, 
                        fontSize: isDesktop ? 16 : 14,
                        fontWeight: FontWeight.w700,
                        shadows: [
                          Shadow(
                            color: Colors.white.withValues(alpha: 0.5),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ] else ...[
              _PrimaryPill(
                label: 'Comenzar',
                gradient: const [_accentA, Color(0xFF06B6D4)],
                onTap: _irARegistro,
                isDesktop: isDesktop,
              ),
              const SizedBox(height: 14),
              const SizedBox(height: 20),
            ],
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════
//  BOTÓN PÍLDORA CON GRADIENTE
// ═══════════════════════════════════════════════════════
class _PrimaryPill extends StatelessWidget {
  final String label;
  final List<Color> gradient;
  final VoidCallback onTap;
  final bool isDesktop;

  const _PrimaryPill({
    required this.label,
    required this.gradient,
    required this.onTap,
    this.isDesktop = false,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: isDesktop ? 65 : 56, 
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              gradient: LinearGradient(colors: gradient),
              boxShadow: [
                BoxShadow(
                  color: gradient.first.withValues(alpha: 0.35),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: isDesktop ? 18 : 16.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(width: 8),
                Icon(Icons.arrow_forward_rounded,
                    color: Colors.white, size: isDesktop ? 22 : 19),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════
//  CLASES PARA RECORTAR LAS IMÁGENES (Curvas)
// ═══════════════════════════════════════════════════════
class _CurvedBottomClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    Path path = Path();
    path.lineTo(0, size.height - 50);
    path.quadraticBezierTo(
      size.width / 2, size.height, 
      size.width, size.height - 50, 
    );
    path.lineTo(size.width, 0);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(CustomClipper<Path> oldClipper) => false;
}

class _DiagonalTopClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    Path path = Path();
    path.moveTo(0, size.height);
    path.lineTo(0, size.height * 0.25);
    path.lineTo(size.width, 0);
    path.lineTo(size.width, size.height);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(CustomClipper<Path> oldClipper) => false;
}

class _WaveBottomClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    Path path = Path();
    path.lineTo(0, size.height - 60); 
    path.cubicTo(
      size.width * 0.25, size.height + 20, 
      size.width * 0.75, size.height - 120, 
      size.width, size.height - 40,         
    );
    path.lineTo(size.width, 0);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(CustomClipper<Path> oldClipper) => false;
}

// ═══════════════════════════════════════════════════════
//  MODELOS
// ═══════════════════════════════════════════════════════
class _SlideData {
  final String imagen;
  final IconData icono;
  final String titulo;
  final String descripcion;
  final List<Color> gradiente;
  final List<_BadgeData> badges;
  final bool esUltima;
  final bool esPrimera;
  final bool esSegunda; 
  final bool esTercera;
  final bool esCuarta;

  const _SlideData({
    required this.imagen,
    required this.icono,
    required this.titulo,
    required this.descripcion,
    required this.gradiente,
    this.badges = const [],
    this.esUltima = false,
    this.esPrimera = false,
    this.esSegunda = false,
    this.esTercera = false,
    this.esCuarta = false,
  });
}

class _BadgeData {
  final IconData icono;
  final Color color;
  final Alignment alignment;

  const _BadgeData(this.icono, this.color, this.alignment);
}