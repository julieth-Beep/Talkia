
const { getMessaging } = require("firebase-admin/messaging");
const UsuarioRepository = require("../repositories/UsuarioRepository");
const db = require("../config/firebase");

class PushNotificationService {

  // ==========================================
  // MANEJO DE TOKENS INVÁLIDOS
  // ==========================================

  static async manejarError(
    error,
    destinatarioId,
    tokenUtilizado
  ) {
    console.warn(
      "Error enviando notificación push:",
      error.code || error.message
    );

    const erroresToken = [
      "messaging/invalid-registration-token",
      "messaging/registration-token-not-registered",
    ];

    if (
      erroresToken.includes(error.code) &&
      tokenUtilizado
    ) {
      try {
        const docRef = db
          .collection("usuarios")
          .doc(destinatarioId);

        await db.runTransaction(async transaction => {
          const doc = await transaction.get(docRef);

          if (
            doc.exists &&
            doc.data().fcmToken === tokenUtilizado
          ) {
            transaction.update(docRef, {
              fcmToken: null,
            });
          }
        });

      } catch (e) {
        console.warn(
          "No se pudo limpiar el token FCM:",
          e.message
        );
      }
    }
  }

  // ==========================================
  // NOTIFICACIÓN DE MENSAJE
  // ==========================================

  static async enviarMensaje({
    destinatarioId,
    remitenteNombre,
    conversacionId,
    remitenteId = "",
    mensaje = "",
    tipoMensaje = "texto",
    esGrupo = false,
    nombreGrupo = "",
  }) {
    let tokenUtilizado = null;

    try {
      if (!destinatarioId || !conversacionId) {
        return false;
      }

      if (
        remitenteId &&
        destinatarioId === remitenteId
      ) {
        return false;
      }

      const usuario =
        await UsuarioRepository.buscarPorId(
          destinatarioId
        );

      if (!usuario?.fcmToken) {
        return false;
      }

      tokenUtilizado = usuario.fcmToken;

      const nombre =
        String(remitenteNombre || "Talkia");

      const titulo =
        esGrupo && nombreGrupo
          ? String(nombreGrupo)
          : nombre;

      let cuerpo;

      if (tipoMensaje === "audio") {
        cuerpo = "Te envió una nota de voz";

      } else if (mensaje) {
        cuerpo = String(mensaje).slice(0, 150);

      } else {
        cuerpo = "Te envió un nuevo mensaje";
      }

      if (esGrupo) {
        cuerpo = `${nombre}: ${cuerpo}`;
      }

      await getMessaging().send({
        token: tokenUtilizado,

        notification: {
          title: titulo,
          body: cuerpo,
        },

        data: {
          tipo: "mensaje",

          conversacionId:
            String(conversacionId),

          remitenteId:
            String(remitenteId),

          remitenteNombre: nombre,

          tipoMensaje:
            String(tipoMensaje),

          esGrupo:
            String(esGrupo),

          nombreGrupo:
            String(nombreGrupo || ""),
        },

        android: {
          priority: "high",

          notification: {
            channelId: "talkia_mensajes",
            sound: "default",
            visibility: "private",
            notificationPriority: "PRIORITY_HIGH",
          },
        },

        apns: {
          payload: {
            aps: {
              sound: "default",
            },
          },
        },
      });

      return true;

    } catch (error) {
      await this.manejarError(
        error,
        destinatarioId,
        tokenUtilizado
      );

      return false;
    }
  }

  // ==========================================
  // NOTIFICACIÓN DE AUDIO
  // ==========================================

  static async enviarAudio(datos) {
    return this.enviarMensaje({
      ...datos,
      tipoMensaje: "audio",
      mensaje: "",
    });
  }

  // ==========================================
  // NOTIFICACIÓN DE MENSAJE GRUPAL
  // ==========================================

  static async enviarMensajeGrupal(datos) {
    return this.enviarMensaje({
      ...datos,
      esGrupo: true,
    });
  }

  // ==========================================
  // NOTIFICACIÓN DE LLAMADA ENTRANTE
  // ==========================================

  static async enviarLlamada({
    destinatarioId,
    remitenteNombre,
    conversacionId,
    remitenteId = "",
    esGrupo = false,
    nombreGrupo = "",
  }) {
    let tokenUtilizado = null;

    try {
      if (!destinatarioId || !conversacionId) {
        return false;
      }

      if (
        remitenteId &&
        destinatarioId === remitenteId
      ) {
        return false;
      }

      const usuario =
        await UsuarioRepository.buscarPorId(
          destinatarioId
        );

      if (!usuario?.fcmToken) {
        return false;
      }

      tokenUtilizado = usuario.fcmToken;

      // Se conserva como mensaje de datos para
      // que Flutter gestione Aceptar y Rechazar.

      await getMessaging().send({
        token: tokenUtilizado,

        data: {
          tipo: "llamada",

          conversacionId:
            String(conversacionId),

          remitenteId:
            String(remitenteId),

          remitenteNombre:
            String(remitenteNombre || "Un contacto"),

          esGrupo:
            String(esGrupo),

          nombreGrupo:
            String(nombreGrupo || ""),

          fecha:
            new Date().toISOString(),
        },

        android: {
          priority: "high",
          ttl: 45000,
        },
      });

      return true;

    } catch (error) {
      await this.manejarError(
        error,
        destinatarioId,
        tokenUtilizado
      );

      return false;
    }
  }

  // ==========================================
  // NOTIFICAR A VARIOS PARTICIPANTES
  // ==========================================

  static async notificarParticipantes({
    participantes,
    remitenteId,
    remitenteNombre,
    conversacionId,
    mensaje = "",
    tipoMensaje = "texto",
    esGrupo = false,
    nombreGrupo = "",
  }) {
    const destinatarios = [
      ...new Set(participantes || []),
    ].filter(
      id => id && id !== remitenteId
    );

    const resultados = await Promise.allSettled(
      destinatarios.map(destinatarioId =>
        this.enviarMensaje({
          destinatarioId,
          remitenteId,
          remitenteNombre,
          conversacionId,
          mensaje,
          tipoMensaje,
          esGrupo,
          nombreGrupo,
        })
      )
    );

    const enviados = resultados.filter(
      resultado =>
        resultado.status === "fulfilled" &&
        resultado.value === true
    ).length;

    return {
      total: destinatarios.length,
      enviados,
      fallidos: destinatarios.length - enviados,
    };
  }
}

module.exports = PushNotificationService;
