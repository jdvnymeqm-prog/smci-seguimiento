---
name: seguridad-smci
description: Reglas de seguridad obligatorias para la Plataforma de Proyectos / Seguimiento de Proyectos SMCI (GAMLP). Usar SIEMPRE antes de cambiar la base de Supabase (migraciones, funciones, RLS, Edge Functions), publicar o desplegar (GitHub, Vercel, GitHub Pages), crear o cambiar scripts y tareas programadas en la PC, tocar la descarga de Google Drive, o manejar credenciales, tokens, claves o archivos de privado/. También al terminar cualquier cambio, para la revisión final.
---

# Seguridad de la Plataforma de Proyectos SMCI

Objetivo de la dueña: que todo lo que se haga o programe quede seguro, que solo ella pueda hacer cambios y que no se pierda información. Ante la duda, elegir la opción más cerrada y preguntar.

## 1. Fuente de verdad y publicación
- La app vigente vive en el repositorio **jdvnymeqm-prog/smci-seguimiento** (rama `main`, se cambia por pull requests que ella aprueba) y se sirve desde Vercel (`smci-seguimiento.vercel.app`) y GitHub Pages.
- La carpeta local `Documentos\Seguimiento de Proyectos SMCI` es una copia ANTIGUA (migraciones hasta 10; GitHub llega a 43 o más). No publicar desde ella: `herramientas/publicar.ps1` se detiene solo si GitHub tiene archivos que la copia no tiene. No quitar esa protección.
- Todo cambio de código va por rama + pull request al repositorio; nunca push directo a `main`; nunca hacer merge en su nombre.
- El repositorio es PÚBLICO: nada secreto entra en él (ver punto 2). Antes de cada commit, buscar secretos en el diff.

## 2. Secretos (nunca leer en voz alta, copiar, imprimir ni subir)
- `privado/` completo, `GUARDAR_TOKEN` / token de Supabase (`sbp_…`), claves de usuarios, keystore y contraseñas del APK.
- `%APPDATA%\rclone\rclone.conf` (permiso total sobre su Google Drive) y `%LOCALAPPDATA%\PlataformaProyectos\cliente-google.json`.
- Secretos de Supabase (`SUPABASE_SERVICE_ROLE_KEY`, `RESPALDO_TOKEN`) y la CLAVE del Apps Script de respaldo.
- En el frontend solo va la clave `sb_publishable_…` (pública por diseño). Cualquier `service_role`, `sb_secret_`, `GOCSPX-`, token JWT o contraseña en `web/`, `js/` o el repo es un incidente: detener y avisar.
- Scripts que necesiten un secreto lo leen ellos mismos del archivo protegido; Claude no lo ve ni lo escribe. Las contraseñas las escribe ella.

## 3. Base de datos (Supabase `awzuhwyrukxzzdbcocer`)
- Toda tabla nueva: `enable row level security` y políticas explícitas. Escritura solo `es_admin()` salvo que el diseño diga otra cosa; lectura con `usuario_activo()` / `puede_ver_unidad`.
- Toda función `security definer`: `set search_path = public`, verificar rol/estado DENTRO (`es_admin()`, `estado_acceso = 'aprobado'`), y `revoke execute ... from anon` salvo que deba ser pública. Hoy son públicas a propósito solo: `latido`, `opciones_registro`, `descarga_semanal_activa`.
- Las cuentas «pendiente» también están autenticadas: ninguna RPC puede confiar solo en `authenticated`.
- Edge Functions: `verify_jwt = true`, salvo `registro` (pública con límite) y `respaldo-drive` (clave propia comparada en tiempo constante). Nueva función pública = pedir permiso explícito a la dueña.
- Después de cada migración: `get_advisors` (security) y comparar con la línea base (avisos aceptados: `authenticated_security_definer_function_executable` por diseño, los 3 `anon` de arriba, `rls_enabled_no_policy` en `app_migraciones` y `latido`). Cualquier aviso nuevo se corrige antes de terminar.
- Bitácora, reprogramaciones y propuestas revisadas no se editan ni se borran.
- Nunca `DELETE` / `DROP` / `TRUNCATE` sin respaldo previo y confirmación de la dueña.

## 4. PC, scripts y tareas programadas
- Scripts instalados en carpetas de su usuario (`%LOCALAPPDATA%\…`, `Documentos\…`); tareas con su usuario, `RunLevel Limited`, nunca como SYSTEM ni con privilegios altos.
- Script descargado de internet: revisarlo completo y comprobar su SHA-256 antes de ejecutarlo; el instalador no debe ejecutar algo distinto de lo revisado.
- Los archivos de `%LOCALAPPDATA%` y `%APPDATA%` se cambian con `run_in_terminal` (las herramientas propias de Claude pueden ver una copia privada de la app).
- No guardar contraseñas en texto plano; si un script necesita una credencial, DPAPI (como `privado/`).
- No desactivar antivirus, firewall, UAC ni cifrado. Si ella lo hizo para una prueba, recordarle reactivarlo.

## 5. Datos: nada se pierde
- Ninguna operación que borre o vacíe (Drive, papelera, base, carpetas) se hace sin copia previa verificada; si la copia falla, no se borra.
- La descarga semanal de Drive mueve a `Documentos\PLATAFORMA DE PROYECTOS`; antes de vaciar la papelera la copia a la PC. Mantener esa regla en la versión local (`%LOCALAPPDATA%\PlataformaProyectos`) y en la publicada (`descargas/PlataformaDeProyectos.ps1` del repo).
- La PC es la única copia de esos archivos: recomendar siempre una segunda copia fuera de la PC.
- Mover en lugar de borrar; papelera en lugar de borrado definitivo.

## 6. Accesos
- Un solo admin (ella). Nuevos admins, cambios de rol o permisos especiales solo con su pedido explícito.
- Usuarios de prueba `*@smci.test` desactivados; no reactivarlos en producción.
- Proyecto de Google Cloud de la descarga de Drive: sin otros miembros.

## Revisión final (antes de decir «listo»)
1. ¿Algún secreto quedó en un archivo publicable, en el chat o en un log? Buscar en el diff.
2. ¿Tablas y funciones nuevas con RLS, `search_path` y verificación de rol? ¿`get_advisors` sin avisos nuevos?
3. ¿Algo puede borrar datos sin copia previa? ¿Falla de forma segura (sin borrar)?
4. ¿Se publicó o desplegó algo sin su aprobación? ¿Desde la fuente correcta?
5. Decir con claridad qué quedó sin verificar y qué debe hacer ella (contraseñas, verificación en dos pasos, aprobar PR).
