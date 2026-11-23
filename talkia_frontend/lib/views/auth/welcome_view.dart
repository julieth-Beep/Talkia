import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'registro_view.dart'; 
import 'login_view.dart';

class WelcomeView extends StatelessWidget {
  const WelcomeView({super.key});

  @override
  Widget build(BuildContext context) {
    const Color bgColor = Colors.white; 
    const Color purpleColor = Color(0xFF4F46E5); 
    const Color greenColor = Color(0xFFA2E80E); 
    const Color darkBlue = Color(0xFF0B193C); 
    const Color lightBlue = Color(0xFF92A5F5); // El azul clarito

    // Detectamos si es pantalla de computadora
    final isDesktop = MediaQuery.of(context).size.width > 800;

    return Scaffold(
      backgroundColor: bgColor, 
      body: Stack(
        children: [
          // ---- CÍRCULOS ORIGINALES (Esquina superior izquierda y derecha) ----
          Positioned(
            top: -30,
            left: -20,
            child: _circle(120, greenColor), 
          ),
          Positioned(
            top: 20,
            left: 100,
            child: _circle(60, darkBlue),
          ),
          Positioned(
            top: -20,
            right: -30,
            child: _circle(100, lightBlue), 
          ),

          // ---- CÍRCULOS EXTRA PARA COMPUTADORA (Lados) ----
          if (isDesktop) ...[
            // Lado Izquierdo
            Positioned(
              top: 250,
              left: -50,
              child: _circle(150, lightBlue), // Círculo grande azul claro
            ),
            Positioned(
              bottom: 150,
              left: 80,
              child: _circle(70, greenColor), // Círculo mediano verde
            ),
            Positioned(
              bottom: 50,
              left: -20,
              child: _circle(90, darkBlue), // Círculo azul oscuro abajo
            ),

            // Lado Derecho
            Positioned(
              top: 300,
              right: -40,
              child: _circle(130, greenColor), // Círculo grande verde
            ),
            Positioned(
              bottom: 200,
              right: 120,
              child: _circle(50, darkBlue), // Círculo pequeño azul oscuro
            ),
            Positioned(
              bottom: -20,
              right: -10,
              child: _circle(110, lightBlue), // Círculo grande azul claro abajo
            ),
          ],

          // ---- CONTENIDO PRINCIPAL ----
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 850), 
                child: Column(
                  children: [
                    const SizedBox(height: 180), 

                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 40.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Conecta sin\nbarreras',
                            style: GoogleFonts.montserrat(
                              fontSize: 54, 
                              fontWeight: FontWeight.w900,
                              color: darkBlue,
                              height: 1.1,
                              letterSpacing: -1.5,
                            ),
                          ),
                          const SizedBox(height: 20),
                          Text(
                            'Habla con el mundo y rompe\nlas barreras del idioma.',
                            style: TextStyle(
                              fontSize: 20, 
                              color: Colors.blueGrey.shade700,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 50),

                          _buildButton(
                            text: 'Sign Up',
                            isFilled: true,
                            color: darkBlue,
                            textColor: Colors.white,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => const RegistroView()),
                              );
                            },
                          ),
                          const SizedBox(height: 20),
                          _buildButton(
                            text: 'Log In',
                            isFilled: false,
                            color: purpleColor, 
                            textColor: purpleColor, 
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => const LoginView()),
                              );
                            },
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 40), 

                    Expanded(
                      child: SizedBox(
                        width: double.infinity,
                        child: Image.network(
                          'https://cdn.cosmos.so/01a10cbe-a561-7ff9-b17a-994b3d39944f?format=webp', 
                          fit: BoxFit.contain, 
                          alignment: Alignment.bottomCenter, 
                          errorBuilder: (context, error, stackTrace) {
                            return const Icon(
                              Icons.image_not_supported, 
                              size: 50, 
                              color: Colors.grey
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _circle(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
      ),
    );
  }

  Widget _buildButton({
    required String text,
    required bool isFilled,
    required Color color,
    required Color textColor,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      width: double.infinity, 
      height: 60, 
      child: Material(
        color: isFilled ? color : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: isFilled ? null : Border.all(color: color, width: 2),
            ),
            alignment: Alignment.center,
            child: Text(
              text,
              style: TextStyle(
                color: textColor,
                fontSize: 18, 
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ),
    );
  }
}