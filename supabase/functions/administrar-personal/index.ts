const cors = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
  'Cache-Control': 'no-store',
};

function responder(status: number, datos: unknown): Response {
  return Response.json(datos, { status, headers: cors });
}

function correoInterno(usuario: string): string {
  const alias = Array.from(usuario, (letra) =>
    letra.charCodeAt(0).toString(16).padStart(2, '0')
  ).join('');
  return 'sire-' + alias + '@cuentas.sire.example';
}

Deno.serve(async (solicitud: Request) => {
  if (solicitud.method === 'OPTIONS') {
    return new Response(null, { status: 204, headers: cors });
  }
  if (solicitud.method !== 'POST') {
    return responder(405, { mensaje: 'Método no permitido.' });
  }

  const auth = solicitud.headers.get('Authorization');
  const clavePublica = solicitud.headers.get('apikey');
  if (!auth?.startsWith('Bearer ') || !clavePublica) {
    return responder(401, { mensaje: 'Vuelve a iniciar sesión.' });
  }

  const url = Deno.env.get('SUPABASE_URL');
  const claveServicio = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  if (!url || !claveServicio) {
    return responder(503, { mensaje: 'El servicio de administración no está disponible.' });
  }

  const cliente = { apikey: clavePublica, Authorization: auth };
  const servicio = {
    apikey: claveServicio,
    Authorization: 'Bearer ' + claveServicio,
    'Content-Type': 'application/json',
  };
  const consultar = (ruta: string, init: RequestInit) =>
    fetch(url + ruta, { ...init, signal: AbortSignal.timeout(10_000) });

  try {
    const identidad = await consultar('/auth/v1/user', { headers: cliente });
    if (!identidad.ok) {
      return responder(401, { mensaje: 'Vuelve a iniciar sesión.' });
    }
    const { id } = await identidad.json();
    const perfil = await consultar(
      '/rest/v1/perfiles_sire?select=rol,activo&usuario_id=eq.' + encodeURIComponent(id),
      { headers: cliente },
    );
    if (!perfil.ok) {
      return responder(503, { mensaje: 'No se pudo verificar el rol.' });
    }
    const [administrador] = await perfil.json();
    if (administrador?.rol !== 'administrador' || administrador.activo !== true) {
      return responder(403, { mensaje: 'Esta operación requiere una cuenta administradora activa.' });
    }

    const entrada = await solicitud.json().catch(() => null);
    const campos = 'usuario_id,nombre_usuario,rol,activo,funcion_operativa,nombre_completo';
    const ruta = '/rest/v1/perfiles_sire?select=' + campos + '&rol=eq.campo';
    const funciones = ['bombero', 'maquinista'];
    if (entrada?.accion === 'listar') {
      const resultado = await consultar(ruta + '&order=nombre_usuario.asc', { headers: servicio });
      if (!resultado.ok) {
        return responder(502, { mensaje: 'No se pudo cargar el personal.' });
      }
      return responder(200, await resultado.json());
    }

    if (entrada?.accion === 'estado' || entrada?.accion === 'funcion' || entrada?.accion === 'nombre') {
      const idPersonal = entrada.usuario_id;
      const estado = entrada.accion === 'estado';
      const cambiarNombre = entrada.accion === 'nombre';
      const nombreCompleto = typeof entrada.nombre_completo === 'string' ? entrada.nombre_completo.trim() : '';
      const cambio = estado
        ? { activo: entrada.activo }
        : cambiarNombre ? { nombre_completo: nombreCompleto } : { funcion_operativa: entrada.funcion_operativa };
      if (typeof idPersonal !== 'string'
        || !/^[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$/i.test(idPersonal)
        || (estado && typeof entrada.activo !== 'boolean')
        || (cambiarNombre && (nombreCompleto.length < 1 || nombreCompleto.length > 160))
        || (!estado && !cambiarNombre && !funciones.includes(entrada.funcion_operativa))
      ) {
        return responder(400, { mensaje: 'Selecciona una cuenta operativa válida.' });
      }
      const resultado = await consultar(ruta + '&usuario_id=eq.' + idPersonal, {
        method: 'PATCH',
        headers: { ...servicio, Prefer: 'return=representation' },
        body: JSON.stringify(cambio),
      });
      if (!resultado.ok) {
        return responder(502, { mensaje: 'No se pudo actualizar la cuenta.' });
      }
      const [cuenta] = await resultado.json();
      return cuenta
        ? responder(200, cuenta)
        : responder(404, { mensaje: 'No se encontró la cuenta operativa.' });
    }

    if (entrada?.accion === 'crear') {
      const nombreCompleto = typeof entrada.nombre_completo === 'string' ? entrada.nombre_completo.trim() : '';
      const nombre = typeof entrada.usuario === 'string' ? entrada.usuario.trim().toLowerCase() : '';
      if (!/^[a-z0-9._-]{3,20}$/.test(nombre) || typeof entrada.pin !== 'string'
        || !/^[0-9]{8}$/.test(entrada.pin) || !funciones.includes(entrada.funcion_operativa)
        || nombreCompleto.length < 1 || nombreCompleto.length > 160
      ) {
        return responder(400, { mensaje: 'Ingresa un usuario, un PIN de 8 dígitos y selecciona Bombero o Maquinista.' });
      }
      const resultado = await consultar('/auth/v1/admin/users', {
        method: 'POST',
        headers: servicio,
        body: JSON.stringify({
          email: correoInterno(nombre),
          password: entrada.pin,
          email_confirm: true,
          app_metadata: {
            sire_usuario: nombre,
            sire_rol: 'campo',
            sire_funcion: entrada.funcion_operativa,
            sire_nombre_completo: nombreCompleto,
          },
        }),
      });
      if (!resultado.ok) {
        const error = await resultado.json().catch(() => null);
        if (resultado.status === 409 || ['email_exists', 'user_already_exists'].includes(error?.code)) {
          return responder(409, { mensaje: 'Ese nombre de usuario ya está registrado.' });
        }
        return responder(502, { mensaje: 'No se pudo crear la cuenta. Actualiza la lista antes de reintentar.' });
      }
      const usuario = await resultado.json();
      return responder(201, {
        usuario_id: usuario.id,
        nombre_usuario: nombre,
        nombre_completo: nombreCompleto,
        rol: 'campo',
        funcion_operativa: entrada.funcion_operativa,
        activo: true,
      });
    }

    return responder(400, { mensaje: 'Operación desconocida.' });
  } catch {
    return responder(503, { mensaje: 'No se pudo completar la operación. Intenta nuevamente.' });
  }
});
