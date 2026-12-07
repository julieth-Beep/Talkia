import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../viewmodels/auth_viewmodel.dart';
import 'login_view.dart';
import 'completarPerfil_view.dart'; 

class RegistroView extends StatefulWidget {
  const RegistroView({Key? key}) : super(key: key);

  @override
  State<RegistroView> createState() => _RegistroViewState();
}

class _RegistroViewState extends State<RegistroView> {
  final _formKey = GlobalKey<FormState>();
  final _nombreController = TextEditingController();
  final _apellidoController = TextEditingController();
  final _correoController = TextEditingController();
  final _passwordController = TextEditingController();
  final _password2Controller = TextEditingController();

  bool _mostrarConfirmar = false;
  bool _obscurePassword = true;
  bool _obscurePassword2 = true;

  @override
  void initState() {
    super.initState();
    _passwordController.addListener(() {
      final debeMostrar = _passwordController.text.isNotEmpty;
      if (debeMostrar != _mostrarConfirmar) {
        setState(() => _mostrarConfirmar = debeMostrar);
      }
    });
  }

  @override
  void dispose() {
    _nombreController.dispose();
    _apellidoController.dispose();
    _correoController.dispose();
    _passwordController.dispose();
    _password2Controller.dispose();
    super.dispose();
  }

  void _submit() async {
    if (_formKey.currentState!.validate()) {
      final viewModel = context.read<AuthViewModel>();
      viewModel.clearError();

      final exito = await viewModel.registrar(
        correo: _correoController.text.trim(),
        password: _passwordController.text.trim(),
        nombre: _nombreController.text.trim(),
        apellido: _apellidoController.text.trim(),
      );

      if (!mounted) return;

      if (exito) {
        final usuarioId = viewModel.usuario?.id;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => CompletarPerfilView(usuarioId: usuarioId!),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(viewModel.errorMessage ?? 'Error desconocido'),
            backgroundColor: const Color(0xFFBA1A1A),
          ),
        );
      }
    }
  }

  InputDecoration _buildInputDecoration({
    required String hintText,
    bool isPassword = false,
    bool isSecondPassword = false,
  }) {
    return InputDecoration(
      hintText: hintText,
      hintStyle: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 15),
      filled: true,
      fillColor: const Color(0xFFF3F4F6), 
      contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20), // Reducido un poco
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
          : isSecondPassword
              ? IconButton(
                  icon: Icon(
                    _obscurePassword2 ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                    color: const Color(0xFF9CA3AF),
                  ),
                  onPressed: () {
                    setState(() {
                      _obscurePassword2 = !_obscurePassword2;
                    });
                  },
                )
              : null,
    );
  }

  Widget _buildFormulario(bool isDesktop) {
    const Color darkBlue = Color(0xFF0B193C);

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            'Crea tu cuenta',
            textAlign: TextAlign.center,
            style: GoogleFonts.montserrat(
              fontSize: isDesktop ? 36 : 32, 
              fontWeight: FontWeight.w900, 
              color: darkBlue,
              height: 1.1,
              letterSpacing: -1.0,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Únete a Talkia para conectar con el mundo.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: isDesktop ? 16 : 15,
              color: const Color(0xFF6B7280),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 24), // Reducido de 32 a 24

          TextFormField(
            controller: _nombreController,
            decoration: _buildInputDecoration(hintText: 'Ingresa tu nombre'),
            validator: (value) => value == null || value.isEmpty ? 'Ingresa tu nombre' : null,
          ),
          const SizedBox(height: 12), // Reducido de 16 a 12

          TextFormField(
            controller: _apellidoController,
            decoration: _buildInputDecoration(hintText: 'Ingresa tu apellido'),
            validator: (value) => value == null || value.isEmpty ? 'Ingresa tu apellido' : null,
          ),
          const SizedBox(height: 12),

          TextFormField(
            controller: _correoController,
            keyboardType: TextInputType.emailAddress,
            decoration: _buildInputDecoration(hintText: 'tu@correo.com'),
            validator: (value) {
              if (value == null || value.isEmpty) return 'Ingresa tu correo';
              if (!value.contains('@')) return 'Correo no válido';
              return null;
            },
          ),
          const SizedBox(height: 12),

          TextFormField(
            controller: _passwordController,
            obscureText: _obscurePassword,
            decoration: _buildInputDecoration(hintText: 'Contraseña', isPassword: true),
            validator: (value) => value != null && value.length < 8 ? 'Mínimo 8 caracteres' : null,
          ),

          AnimatedSize(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeInOut,
            child: _mostrarConfirmar
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _password2Controller,
                        obscureText: _obscurePassword2,
                        decoration: _buildInputDecoration(hintText: 'Confirmar contraseña', isSecondPassword: true),
                        validator: (value) {
                          if (!_mostrarConfirmar) return null;
                          if (value == null || value.isEmpty) return 'Confirma tu contraseña';
                          if (value != _passwordController.text) return 'Las contraseñas no coinciden';
                          return null;
                        },
                      ),
                    ],
                  )
                : const SizedBox.shrink(),
          ),

          const SizedBox(height: 24), // Reducido de 36 a 24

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
                      'Registrarse',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
          ),

          const SizedBox(height: 20),

          Row(
            children: [
              const Expanded(child: Divider(color: Color(0xFFE5E7EB))),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'O',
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

          SizedBox(
            width: double.infinity,
            height: 56,
            child: OutlinedButton(
              onPressed: () {
                Navigator.pushReplacement(
                  context, 
                  MaterialPageRoute(builder: (context) => const LoginView())
                );
              },
              style: OutlinedButton.styleFrom(
                foregroundColor: darkBlue,
                side: const BorderSide(color: Color(0xFFE5E7EB)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              child: const Text(
                'Iniciar sesión', 
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white, 
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isDesktop = constraints.maxWidth > 800;

          // ==========================================
          // DISEÑO PARA COMPUTADORA (Sin scroll, centrado)
          // ==========================================
          if (isDesktop) {
            return Row(
              children: [
                // Formulario a la izquierda
                Expanded(
                  flex: 5,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 60.0, vertical: 20.0),
                    // Usamos Center para que quede al medio y no haya scroll
                    child: Center(
                      child: SingleChildScrollView(
                        // Si la pantalla es extremadamente baja, este scroll interno salva la vida
                        // pero con los tamaños reducidos, no debería aparecer en pantallas normales
                        physics: const ClampingScrollPhysics(),
                        child: _buildFormulario(true),
                      ),
                    ),
                  ),
                ),
                
                // Imagen con curva a la IZQUIERDA
                Expanded(
                  flex: 4,
                  child: ClipPath(
                    clipper: _CurvedLeftClipper(), 
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.network(
                          'https://cdn.cosmos.so/5a9b1cf8-9b18-4fb7-8bcc-c344a3032d4f?format=webp',
                          fit: BoxFit.cover,
                        ),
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
                        Positioned(
                          top: 40,
                          right: 40,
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
              ],
            );
          }

          // ==========================================
          // DISEÑO PARA MÓVIL (Con scroll, imagen arriba)
          // ==========================================
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: IntrinsicHeight(
                child: Column(
                  children: [
                    Container(
                      width: double.infinity,
                      height: constraints.maxHeight * 0.28, 
                      color: const Color(0xFFF3F4F6), 
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.network(
                            'https://cdn.cosmos.so/5a9b1cf8-9b18-4fb7-8bcc-c344a3032d4f?format=webp',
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
}

// ==========================================
// CLASE PARA HACER LA CURVA A LA IZQUIERDA (Modo PC)
// ==========================================
class _CurvedLeftClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    Path path = Path();
    
    path.lineTo(size.width, 0);
    path.lineTo(size.width, size.height);
    path.lineTo(0, size.height);
    
    path.quadraticBezierTo(
      80, size.height * 0.5, 
      0, 0,                  
    );

    path.close();
    return path;
  }

  @override
  bool shouldReclip(CustomClipper<Path> oldClipper) => false;
}