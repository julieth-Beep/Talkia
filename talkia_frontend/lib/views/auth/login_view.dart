import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../viewmodels/auth_viewmodel.dart';
import 'registro_view.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_sign_in/google_sign_in.dart';
import '../home/InicioIngreso.dart';
import 'recuperarContraseña_view.dart';
import 'google_web_button.dart';
import '../admin/AdminHomeView.dart';

class LoginView extends StatefulWidget {
  const LoginView({super.key});

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  final _formKey = GlobalKey<FormState>();
  final _correoController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _yaNavego = false;
  bool _obscurePassword = true; 

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AuthViewModel>().inicializarGoogleSignIn();
    });
  }

  @override
  void dispose() {
    _correoController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _navegarAInicio() {
    if (_yaNavego || !mounted) return;
    _yaNavego = true;

    final esAdmin = context.read<AuthViewModel>().usuario?.rol == "admin";

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) =>
            esAdmin ? const AdminHomeView() : const InicioIngresoView(),
      ),
    );
  }

  void _mostrarError(String mensaje) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensaje),
        backgroundColor: const Color(0xFFBA1A1A),
      ),
    );
  }

  void _submit() async {
    if (_formKey.currentState!.validate()) {
      final viewModel = context.read<AuthViewModel>();
      viewModel.clearError();

      final exito = await viewModel.iniciarSesion(
        correo: _correoController.text.trim(),
        password: _passwordController.text.trim(),
      );

      if (!mounted) return;

      if (exito) {
        _navegarAInicio();
      } else {
        _mostrarError(viewModel.errorMessage ?? 'Error desconocido');
      }
    }
  }

  Future<void> _iniciarSesionGoogle() async {
    final viewModel = context.read<AuthViewModel>();
    final exito = await viewModel.iniciarSesionConGoogle();
    if (!mounted) return;
    if (exito) {
      _navegarAInicio();
    } else if (viewModel.errorMessage != null) {
      _mostrarError(viewModel.errorMessage!);
    }
  }

  InputDecoration _buildInputDecoration({
    required String hintText,
    bool isPassword = false,
  }) {
    return InputDecoration(
      hintText: hintText,
      hintStyle: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 15),
      filled: true,
      fillColor: const Color(0xFFF3F4F6), 
      contentPadding: const EdgeInsets.symmetric(vertical: 20, horizontal: 20),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0xFF0B193C), width: 1.5), 
      ),
      suffixIcon: isPassword
          ? IconButton(
              icon: Icon(
                _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                color: const Color(0xFF9CA3AF),
              ),
              onPressed: () {
                setState(() {
                  _obscurePassword = !_obscurePassword;
                });
              },
            )
          : null,
    );
  }

  // Formulario reutilizable (para PC y Móvil)
  Widget _buildFormulario(bool isDesktop) {
    const Color darkBlue = Color(0xFF0B193C);

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        // En PC, los Spacers centran el formulario verticalmente.
        // En móvil, no los usamos para que fluya normal.
        children: [
          if (isDesktop) const Spacer(flex: 1), // Centrado vertical para PC

          // --- TÍTULOS ---
          Text(
            'Welcome Back',
            textAlign: TextAlign.center,
            style: GoogleFonts.montserrat(
              fontSize: isDesktop ? 38 : 32, 
              fontWeight: FontWeight.w900, 
              color: darkBlue,
              height: 1.1,
              letterSpacing: -1.0,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Habla con el mundo, sin barreras de idioma.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: isDesktop ? 16 : 15,
              color: const Color(0xFF6B7280),
              height: 1.4,
            ),
          ),
          
          const SizedBox(height: 36), 

          // --- CAMPOS DE TEXTO ---
          TextFormField(
            controller: _correoController,
            keyboardType: TextInputType.emailAddress,
            decoration: _buildInputDecoration(
              hintText: 'Enter email',
            ),
            validator: (value) {
              if (value == null || value.isEmpty) return 'Ingresa tu correo';
              if (!value.contains('@')) return 'Correo no válido';
              return null;
            },
          ),
          const SizedBox(height: 16),

          TextFormField(
            controller: _passwordController,
            obscureText: _obscurePassword,
            decoration: _buildInputDecoration(
              hintText: 'Password',
              isPassword: true,
            ),
            validator: (value) => value != null && value.isEmpty
                ? 'Ingresa tu contraseña'
                : null,
          ),
          const SizedBox(height: 16),

          // --- REMEMBER ME & FORGOT PASSWORD ---
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: Checkbox(
                      value: false, 
                      onChanged: (value) {},
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(4),
                      ),
                      activeColor: darkBlue,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Remember me',
                    style: TextStyle(fontSize: 14, color: Color(0xFF6B7280)),
                  ),
                ],
              ),
              TextButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const ForgotPasswordScreen(),
                    ),
                  );
                },
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  'Forgot password?',
                  style: TextStyle(
                    fontSize: 14,
                    color: darkBlue,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          
          const SizedBox(height: 36), 

          // --- BOTÓN DE LOG IN ---
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton(
              onPressed: context.watch<AuthViewModel>().isLoading ? null : _submit,
              style: ElevatedButton.styleFrom(
                backgroundColor: darkBlue, 
                foregroundColor: Colors.white,
                disabledBackgroundColor: darkBlue.withOpacity(0.6),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                elevation: 0,
              ),
              child: context.watch<AuthViewModel>().isLoading
                  ? const SizedBox(
                      height: 24,
                      width: 24,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                    )
                  : const Text(
                      'Log In',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
          ),
          
          // En móvil, el Spacer empuja Google hacia abajo. En PC, lo dejamos estático.
          if (!isDesktop) const Spacer(flex: 2) else const SizedBox(height: 40),

          // --- SIGN IN WITH (Google) ---
          Row(
            children: [
              const Expanded(child: Divider(color: Color(0xFFE5E7EB))),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'Sign in with',
                  style: TextStyle(
                    color: const Color(0xFF6B7280).withOpacity(0.8),
                    fontSize: 13,
                  ),
                ),
              ),
              const Expanded(child: Divider(color: Color(0xFFE5E7EB))),
            ],
          ),
          const SizedBox(height: 20),

          kIsWeb
              ? const _BotonGoogleWeb() 
              : _buildSocialButton(
                  icon: Icons.g_mobiledata,
                  color: const Color(0xFFDB4437), 
                  onTap: context.watch<AuthViewModel>().isLoading ? () {} : _iniciarSesionGoogle,
                ),

          const SizedBox(height: 24),

          // --- SIGN UP ---
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                "Don't have an account? ",
                style: TextStyle(fontSize: 14, color: Color(0xFF6B7280)),
              ),
              GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const RegistroView(),
                    ),
                  );
                },
                child: const Text(
                  'Sign Up',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: darkBlue,
                  ),
                ),
              ),
            ],
          ),

          if (isDesktop) const Spacer(flex: 1), // Centrado vertical para PC
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final usuario = context.watch<AuthViewModel>().usuario;

    if (kIsWeb && usuario != null && !_yaNavego) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _navegarAInicio();
      });
    }

    return Scaffold(
      backgroundColor: Colors.white, 
      body: LayoutBuilder(
        builder: (context, constraints) {
          // Detectar si es modo PC (pantallas mayores a 800px)
          final isDesktop = constraints.maxWidth > 800;

          // ==========================================
          // DISEÑO PARA COMPUTADORA (Layout de 2 columnas)
          // ==========================================
          if (isDesktop) {
            return Row(
              children: [
                // ---- IMAGEN CON CURVA A LA DERECHA ----
                // Cambia flex: 4 por flex: 5 si quieres la imagen más ancha.
                Expanded(
                  flex: 4, // 44.4% de la pantalla
                  child: ClipPath(
                    clipper: _CurvedRightClipper(), // <-- CURVA MIRANDO A LA DERECHA
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.network(
                          'https://cdn.cosmos.so/5387cba3-e248-4b78-b009-0c26ee869279?format=webp',
                          fit: BoxFit.cover,
                        ),
                        // Texto de CINEMA opcional
                        const Center(
                          child: Text(
                            "T A L K I A",
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 50,
                              fontWeight: FontWeight.w300,
                              letterSpacing: 20,
                            ),
                          ),
                        ),
                        // Botón flotante
                        Positioned(
                          top: 40,
                          left: 40,
                          child: TextButton.icon(
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
                            label: const Text(
                              'Volver al inicio',
                              style: TextStyle(color: Colors.white, fontSize: 16),
                            ),
                            style: TextButton.styleFrom(
                              backgroundColor: Colors.black.withOpacity(0.3),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // ---- FORMULARIO ----
                Expanded(
                  flex: 5, // 55.5% de la pantalla
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 60.0, vertical: 40.0),
                    child: _buildFormulario(true), // Llamamos al formulario centrado
                  ),
                ),
              ],
            );
          }

          // ==========================================
          // DISEÑO PARA MÓVIL (El que ya teníamos)
          // ==========================================
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: IntrinsicHeight(
                child: Column(
                  children: [
                    // Imagen superior
                    Container(
                      width: double.infinity,
                      height: constraints.maxHeight * 0.28, 
                      color: const Color(0xFFF3F4F6), 
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.network(
                            'https://cdn.cosmos.so/5387cba3-e248-4b78-b009-0c26ee869279?format=webp',
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return const Center(
                                child: Icon(Icons.broken_image, color: Colors.grey, size: 50),
                              );
                            },
                          ),
                          Container(
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Colors.black45, Colors.transparent],
                                stops: [0.0, 0.3],
                              ),
                            ),
                          ),
                          SafeArea(
                            bottom: false,
                            child: Align(
                              alignment: Alignment.topLeft,
                              child: Padding(
                                padding: const EdgeInsets.only(left: 8, top: 8),
                                child: TextButton.icon(
                                  onPressed: () => Navigator.pop(context),
                                  icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 18),
                                  label: const Text(
                                    'Back',
                                    style: TextStyle(
                                      color: Colors.white, 
                                      fontSize: 16, 
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Tarjeta blanca inferior
                    Expanded(
                      child: Transform.translate(
                        offset: const Offset(0, -30), 
                        child: Container(
                          width: double.infinity,
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.only(
                              topLeft: Radius.circular(32),
                              topRight: Radius.circular(32),
                            ),
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 30.0),
                          child: _buildFormulario(false), 
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSocialButton({
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(50),
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFFE5E7EB)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Icon(icon, color: color, size: 30),
      ),
    );
  }
}

// ==========================================
// CLASE PARA HACER LA CURVA A LA DERECHA (Invasiva)
// ==========================================
class _CurvedRightClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    Path path = Path();
    
    // Empezamos en la esquina superior izquierda
    path.lineTo(0, 0);
    // Bajamos recto por el lado izquierdo
    path.lineTo(0, size.height);
    
    // Vamos hacia la derecha hasta la base
    path.lineTo(size.width, size.height);
    
    // Hacemos la curva cóncava hacia la derecha (se mete hacia la imagen)
    // Empezamos desde abajo a la derecha (size.width, size.height)
    path.quadraticBezierTo(
      size.width - 80, size.height * 0.5, // Punto de control (hacia la izquierda)
      size.width, 0,                      // Termina en la esquina superior derecha
    );

    path.close();
    return path;
  }

  @override
  bool shouldReclip(CustomClipper<Path> oldClipper) => false;
}

class _BotonGoogleWeb extends StatelessWidget {
  const _BotonGoogleWeb();

  @override
  Widget build(BuildContext context) {
    return buildGoogleWebButton();
  }
}