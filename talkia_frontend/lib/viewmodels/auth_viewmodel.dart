
import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/models/Usuario_Model.dart';
import '../data/services/Usuario_Service.dart';

class AuthViewModel extends ChangeNotifier
    with WidgetsBindingObserver {

  bool _isLoading = false;
  String? _errorMessage;
  UsuarioModel? _usuario;
  String? _token;

  bool _googleInicializado = false;
  bool _googleListo = false;

  StreamSubscription<GoogleSignInAuthenticationEvent>? _googleSub;

  // SISTEMA DE PRESENCIA
  Timer? _timerPresencia;
  bool _appActiva = true;
  bool _cerrandoSesion = false;
  bool _disposed = false;

  Future<void> _colaPresencia = Future<void>.value();

  AuthViewModel() {
    WidgetsBinding.instance.addObserver(this);

    final estado = WidgetsBinding.instance.lifecycleState;

    _appActiva = estado == null ||
        estado == AppLifecycleState.resumed;
  }

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  UsuarioModel? get usuario => _usuario;
  String? get token => _token;
  bool get googleListo => _googleListo;

  // ==========================================
  // SISTEMA DE PRESENCIA
  // ==========================================

  Future<void> _enviarPresencia(bool enLinea) {
    final usuarioId = _usuario?.id;

    if (usuarioId == null || _token == null) {
      return Future<void>.value();
    }

    _colaPresencia = _colaPresencia.then((_) async {
      if (_usuario?.id != usuarioId || _token == null) {
        return;
      }

      if (enLinea &&
          (!_appActiva || _cerrandoSesion || _disposed)) {
        return;
      }

      try {
        await UsuarioService.actualizarPresencia(
          usuarioId: usuarioId,
          enLinea: enLinea,
        );
      } catch (e) {
        debugPrint("Error actualizando presencia: $e");
      }
    });

    return _colaPresencia;
  }

  void _iniciarPresencia() {
    _timerPresencia?.cancel();

    if (_usuario?.id == null ||
        _token == null ||
        !_appActiva ||
        _cerrandoSesion ||
        _disposed) {
      return;
    }

    unawaited(_enviarPresencia(true));

    // Mantener actualizado el estado cada 30 segundos.
    _timerPresencia = Timer.periodic(
      const Duration(seconds: 30),
      (_) {
        if (_appActiva && !_cerrandoSesion) {
          unawaited(_enviarPresencia(true));
        }
      },
    );
  }

  Future<void> _detenerPresencia() async {
    _timerPresencia?.cancel();
    _timerPresencia = null;

    await _enviarPresencia(false);
  }

  // Detectar si la aplicación está abierta
  // o pasa a segundo plano.
  @override
  void didChangeAppLifecycleState(
    AppLifecycleState state,
  ) {
    if (_disposed || _cerrandoSesion) return;

    if (state == AppLifecycleState.resumed) {
      _appActiva = true;
      _iniciarPresencia();

    } else if (
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {

      _appActiva = false;
      unawaited(_detenerPresencia());
    }
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  // ==========================================
  // REGISTRO
  // ==========================================

  Future<bool> registrar({
    required String correo,
    required String password,
    required String nombre,
    required String apellido,
  }) async {
    _setLoading(true);

    try {
      _usuario = await UsuarioService.registrar(
        correo: correo,
        password: password,
        nombre: nombre,
        apellido: apellido,
      );

      _setLoading(false);

      return true;

    } catch (e) {
      _setError(
        e.toString().replaceFirst('Exception: ', ''),
      );

      return false;
    }
  }

  // ==========================================
  // INICIAR SESIÓN
  // ==========================================

  Future<bool> iniciarSesion({
    required String correo,
    required String password,
  }) async {
    _setLoading(true);

    try {
      final resultado =
          await UsuarioService.iniciarSesion(
        correo: correo,
        password: password,
      );

      _usuario = resultado["usuario"];
      _token = resultado["token"];
      _cerrandoSesion = false;

      // Activar estado en línea.
      _iniciarPresencia();

      _setLoading(false);

      return true;

    } catch (e) {
      _setError(
        e.toString().replaceFirst('Exception: ', ''),
      );

      return false;
    }
  }

  // ==========================================
  // COMPLETAR PERFIL
  // ==========================================

  Future<bool> completarPerfil({
    required String id,
    String? username,
    String? idiomaPredeterminado,
    String? fotoUrl,
  }) async {
    _setLoading(true);

    try {
      _usuario = await UsuarioService.completarPerfil(
        id: id,
        username: username,
        idiomaPredeterminado: idiomaPredeterminado,
        fotoUrl: fotoUrl,
      );

      _setLoading(false);

      return true;

    } catch (e) {
      _setError(
        e.toString().replaceFirst('Exception: ', ''),
      );

      return false;
    }
  }

  // ==========================================
  // CERRAR SESIÓN
  // ==========================================

  Future<void> cerrarSesion() async {
    if (_cerrandoSesion) return;

    _cerrandoSesion = true;

    // Marcar como desconectado antes de borrar el token.
    await _detenerPresencia();

    try {
      final googleSignIn = GoogleSignIn.instance;
      await googleSignIn.signOut();
    } catch (_) {
      // Ignorar si no había sesión de Google.
    }

    // Eliminar el token guardado en el dispositivo.
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove("token");
    } catch (e) {
      debugPrint("Error eliminando token: $e");
    }

    _usuario = null;
    _token = null;
    _errorMessage = null;
    _isLoading = false;
    _cerrandoSesion = false;

    notifyListeners();
  }

  void _setLoading(bool value) {
    _isLoading = value;

    if (value) {
      _errorMessage = null;
    }

    notifyListeners();
  }

  void _setError(String message) {
    _isLoading = false;
    _errorMessage = message;
    notifyListeners();
  }

  // ==========================================
  // GOOGLE SIGN-IN
  // ==========================================

  Future<void> inicializarGoogleSignIn() async {
    if (_googleInicializado) {
      if (!_googleListo) {
        _googleListo = true;
        notifyListeners();
      }

      return;
    }

    try {
      final googleSignIn = GoogleSignIn.instance;

      if (kIsWeb) {
        await googleSignIn.initialize(
          clientId:
              "61499064639-ploo04oufa9dtqh2a5eibpovg7nlpr2o.apps.googleusercontent.com",
        );
      } else {
        await googleSignIn.initialize(
          serverClientId:
              "61499064639-ploo04oufa9dtqh2a5eibpovg7nlpr2o.apps.googleusercontent.com",
        );
      }

      // Listener para Flutter Web.
      if (kIsWeb) {
        _googleSub = googleSignIn.authenticationEvents.listen(
          (event) async {
            if (event is GoogleSignInAuthenticationEventSignIn &&
                !_cerrandoSesion &&
                !_disposed) {
              await _procesarLoginGoogle(event.user);
            }
          },
          onError: (error) {
            _setError("Error con Google: $error");
          },
        );
      }

      _googleInicializado = true;

    } catch (e) {
      _errorMessage =
          "Error al inicializar Google Sign-In: $e";

    } finally {
      _googleListo = true;
      notifyListeners();
    }
  }

  // Inicio de sesión con Google en Android/iOS.
  Future<bool> iniciarSesionConGoogle() async {
    _setLoading(true);

    try {
      final googleSignIn = GoogleSignIn.instance;
      final cuentaGoogle =
          await googleSignIn.authenticate();

      await _procesarLoginGoogle(cuentaGoogle);

      return _usuario != null;

    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        _isLoading = false;
        notifyListeners();

        return false;
      }

      _setError(
        "Error al iniciar sesión con Google: "
        "${e.description ?? e.code}",
      );

      return false;

    } catch (e) {
      _setError(
        e.toString().replaceFirst('Exception: ', ''),
      );

      return false;
    }
  }

  Future<void> _procesarLoginGoogle(
    GoogleSignInAccount cuentaGoogle,
  ) async {
    _setLoading(true);

    try {
      final autenticacion =
          cuentaGoogle.authentication;

      final idToken = autenticacion.idToken;

      if (idToken == null) {
        throw Exception(
          "No se pudo obtener el token de Google.",
        );
      }

      final resultado =
          await UsuarioService.loginConGoogle(
        idToken: idToken,
      );

      _usuario = resultado["usuario"];
      _token = resultado["token"];
      _cerrandoSesion = false;

      // Activar presencia también con Google.
      _iniciarPresencia();

      _setLoading(false);

    } catch (e) {
      _setError(
        e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  // ==========================================
  // RECUPERACIÓN DE CONTRASEÑA
  // ==========================================

  Future<bool> solicitarRecuperacion({
    required String correo,
  }) async {
    _setLoading(true);

    try {
      await UsuarioService.solicitarRecuperacion(
        correo: correo,
      );

      _setLoading(false);

      return true;

    } catch (e) {
      _setError(
        e.toString().replaceFirst('Exception: ', ''),
      );

      return false;
    }
  }

  Future<bool> restablecerContrasena({
    required String correo,
    required String token,
    required String nuevaPassword,
  }) async {
    _setLoading(true);

    try {
      await UsuarioService.restablecerContrasena(
        correo: correo,
        token: token,
        nuevaPassword: nuevaPassword,
      );

      _setLoading(false);

      return true;

    } catch (e) {
      _setError(
        e.toString().replaceFirst('Exception: ', ''),
      );

      return false;
    }
  }

  // ==========================================
  // FOTO DE PERFIL
  // ==========================================

  Future<bool> actualizarFotoPerfil({
    required File foto,
  }) async {
    if (_usuario?.id == null) return false;

    _setLoading(true);

    try {
      _usuario =
          await UsuarioService.actualizarFotoPerfil(
        usuarioId: _usuario!.id!,
        foto: foto,
      );

      _setLoading(false);

      return true;

    } catch (e) {
      _setError(
        e.toString().replaceFirst('Exception: ', ''),
      );

      return false;
    }
  }

  // ==========================================
  // DATOS PERSONALES
  // ==========================================

  Future<bool> actualizarDatosPersonales({
    String? nombre,
    String? apellido,
    String? correo,
  }) async {
    if (_usuario?.id == null) return false;

    _setLoading(true);

    try {
      _usuario =
          await UsuarioService.actualizarDatosPersonales(
        usuarioId: _usuario!.id!,
        nombre: nombre,
        apellido: apellido,
        correo: correo,
      );

      _setLoading(false);

      return true;

    } catch (e) {
      _setError(
        e.toString().replaceFirst('Exception: ', ''),
      );

      return false;
    }
  }

  // ==========================================
  // INFORMACIÓN DEL PERFIL
  // ==========================================

  Future<bool> actualizarInfo({
    required String info,
  }) async {
    if (_usuario?.id == null) return false;

    _setLoading(true);

    try {
      _usuario = await UsuarioService.actualizarInfo(
        usuarioId: _usuario!.id!,
        info: info,
      );

      _setLoading(false);

      return true;

    } catch (e) {
      _setError(
        e.toString().replaceFirst('Exception: ', ''),
      );

      return false;
    }
  }

  // ==========================================
  // LIBERAR RECURSOS
  // ==========================================

  @override
  void dispose() {
    _disposed = true;

    WidgetsBinding.instance.removeObserver(this);

    _timerPresencia?.cancel();
    _timerPresencia = null;

    _googleSub?.cancel();

    super.dispose();
  }
}
