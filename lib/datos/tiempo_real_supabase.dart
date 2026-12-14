import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

/// Observa los cambios que Supabase autoriza para la sesión vigente.
/// Cada evento solicita una nueva lectura de los datos mediante PostgREST.
Stream<void> cambiosIncidentes(
  Uri url,
  String clavePublica,
  Future<String> Function() tokenVigente,
) {
  late StreamController<void> controlador;
  WebSocketChannel? canal;
  StreamSubscription<dynamic>? escucha;
  Timer? pulso;
  Timer? reintento;
  Timer? esperaUnion;
  var cerrado = false;
  var referencia = 0;
  String? pulsoPendiente;
  var demora = 1;

  void desconectar() {
    pulso?.cancel();
    esperaUnion?.cancel();
    pulsoPendiente = null;
    unawaited(escucha?.cancel());
    escucha = null;
    final anterior = canal;
    canal = null;
    if (anterior != null) unawaited(anterior.sink.close());
  }

  late void Function() conectar;
  void reconectar() {
    if (cerrado || reintento?.isActive == true) return;
    desconectar();
    reintento = Timer(Duration(seconds: demora), conectar);
    demora = (demora * 2).clamp(1, 30);
  }

  conectar = () {
    if (cerrado) return;
    final destino = url.replace(
      scheme: url.scheme == 'https' ? 'wss' : 'ws',
      path: '/realtime/v1/websocket',
      queryParameters: {'apikey': clavePublica, 'vsn': '1.0.0'},
    );
    try {
      final socket = WebSocketChannel.connect(destino);
      canal = socket;
      final union = (++referencia).toString();
      void enviar(
        String tema,
        String evento,
        Map<String, dynamic> datos,
        String ref,
      ) {
        socket.sink.add(
          jsonEncode({
            'topic': tema,
            'event': evento,
            'payload': datos,
            'ref': ref,
          }),
        );
      }

      escucha = socket.stream.listen(
        (mensaje) {
          if (cerrado || canal != socket) return;
          try {
            final datos = jsonDecode(mensaje as String) as Map<String, dynamic>;
            final evento = datos['event'];
            if (evento == 'phx_reply' && datos['ref'] == union) {
              if (datos['payload']['status'] != 'ok') {
                reconectar();
                return;
              }
              esperaUnion?.cancel();
              demora = 1;
              controlador.add(null);
            } else if (evento == 'phx_reply' &&
                datos['ref'] == pulsoPendiente) {
              pulsoPendiente = null;
            } else if (evento == 'postgres_changes') {
              controlador.add(null);
            } else if (evento == 'phx_error' || evento == 'phx_close') {
              reconectar();
            }
          } catch (_) {
            reconectar();
          }
        },
        onError: (Object error) {
          if (canal == socket) reconectar();
        },
        onDone: () {
          if (canal == socket) reconectar();
        },
      );
      unawaited(
        socket.ready
            .then((_) async {
              var token = await tokenVigente();
              if (cerrado || canal != socket) return;
              enviar('realtime:sire-incidentes', 'phx_join', {
                'config': {
                  'broadcast': {'ack': false, 'self': false},
                  'presence': {'key': ''},
                  'postgres_changes': [
                    for (final tabla in [
                      'incidentes',
                      'incidente_unidades',
                      'marcas_unidad',
                      'informes_unidad',
                      'cancelaciones_incidente',
                      'validaciones_cancelacion',
                    ])
                      {'event': '*', 'schema': 'public', 'table': tabla},
                  ],
                },
                'access_token': token,
              }, union);
              esperaUnion = Timer(const Duration(seconds: 15), reconectar);
              pulso = Timer.periodic(const Duration(seconds: 20), (_) async {
                if (pulsoPendiente != null) {
                  reconectar();
                  return;
                }
                pulsoPendiente = (++referencia).toString();
                enviar('phoenix', 'heartbeat', {}, pulsoPendiente!);
                try {
                  final renovado = await tokenVigente();
                  if (cerrado || canal != socket) return;
                  if (renovado != token) {
                    enviar('realtime:sire-incidentes', 'access_token', {
                      'access_token': renovado,
                    }, (++referencia).toString());
                    token = renovado;
                  }
                } catch (_) {
                  if (canal == socket) reconectar();
                }
              });
            })
            .catchError((Object error) {
              if (canal == socket) reconectar();
            }),
      );
    } catch (_) {
      reconectar();
    }
  };
  controlador = StreamController<void>(
    onListen: conectar,
    onCancel: () {
      cerrado = true;
      reintento?.cancel();
      desconectar();
    },
  );
  return controlador.stream;
}
