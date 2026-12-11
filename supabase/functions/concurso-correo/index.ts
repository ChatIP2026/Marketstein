// @ts-nocheck
// Correos del Concurso de proyectos (salen por el mismo Apps Script que el resto de Rabbit):
//  - { accion: "acceso", id? }           → contraseña de cada persona. Solo Marketing (sesión del panel). Con "id" se reenvía a una persona.
//  - { accion: "finalistas", id, clave } → aviso a todo iPartner. Solo el jurado, después de revelar. Se envía una sola vez.
//  - { accion: "ganador", id, clave }    → aviso a todo iPartner. Solo el jurado, después de revelar. Se envía una sola vez.
// Publicar con "Verify JWT" apagado.
import { createClient } from "npm:@supabase/supabase-js@2.45.4";

const sb = createClient(Deno.env.get("SUPABASE_URL"), Deno.env.get("SUPABASE_SERVICE_ROLE_KEY"));
const CORREO_URL = Deno.env.get("CORREO_URL");
const CORREO_CLAVE = Deno.env.get("CORREO_CLAVE");
const PANEL = "https://rabbit-ipartner.vercel.app";
const IMG = `${PANEL}/borradores`;
const CORS = { "Access-Control-Allow-Origin": "*", "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info", "Access-Control-Allow-Methods": "POST, OPTIONS" };
const resp = (d, s = 200) => new Response(JSON.stringify(d), { status: s, headers: { ...CORS, "Content-Type": "application/json" } });
const esc = (x) => String(x ?? "").replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" })[c]);
const TIPO = { A: "Proyectos 2026", B: "Ideas 2027" };
const FOTOS = ["aixa", "alonso", "andres", "antonio", "ariana", "brenda", "carlos", "dalia", "darwin", "flor", "gaddiel", "gustavo", "hilary", "jose", "juan", "julian", "kassandra", "lender", "luis", "manuel", "mario", "mauricio", "nicol", "oscar", "paola", "pierina", "romano", "sofia", "susana"];
const sinTilde = (x) => String(x || "").normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase();
// "Nicol" + "de la Cruz Vega" → "Nicol de la Cruz"
const corto = (n, a) => { const o = []; for (const x of String(a || "").trim().split(/\s+/).filter(Boolean)) { o.push(x); if (!/^(de|del|la|las|los)$/i.test(x)) break; } return (n + " " + o.join(" ")).trim(); };
const foto = (nombre, t) => {
  const k = sinTilde(nombre).split(" ")[0];
  return FOTOS.includes(k)
    ? `<img src="${IMG}/cc-fotos/${k}.jpg" width="${t}" height="${t}" alt="" style="display:block;border-radius:50%;border:0">`
    : `<div style="width:${t}px;height:${t}px;line-height:${t}px;border-radius:50%;background:#fff3c4;color:#7a5c00;font-weight:700;font-size:${Math.round(t / 2.6)}px;text-align:center">${esc(String(nombre || "?")[0])}</div>`;
};
const fechaCorta = (t) => { const p = {}; new Intl.DateTimeFormat("es-PE", { timeZone: "America/Lima", weekday: "short", day: "numeric", month: "short" }).formatToParts(new Date(t)).forEach((x) => p[x.type] = x.value.replace(".", "")); return `${p.weekday} ${p.day} ${p.month}`; };

const marco = (titulo, icono, cuerpo, pie) => `<!doctype html><html lang="es"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>${titulo}</title></head>
<body style="margin:0;background:#f2f2f2">
<div style="font-family:Inter,Arial,sans-serif;background:#f2f2f2;padding:32px 14px">
 <div style="max-width:520px;margin:0 auto;background:#ffffff;border-radius:20px;overflow:hidden;border:1px solid #e8e8e8">
  <div style="background:#0a0a0a;padding:22px 28px">
   <table role="presentation" cellpadding="0" cellspacing="0"><tr>
    <td style="vertical-align:middle"><div style="background:#fff;border-radius:12px;padding:6px;line-height:0"><img src="${IMG}/rabbit-correo.png" alt="Rabbit" width="32" height="32" style="display:block;border:0"></div></td>
    <td style="vertical-align:middle;padding-left:12px;color:#fff;font-size:17px">rabbit ai</td>
   </tr></table>
  </div>
  <div style="padding:34px 28px 30px">
   <img src="${IMG}/${icono}" width="56" height="56" alt="" style="display:block;border:0;margin:0 auto 20px">
${cuerpo}
  </div>
  <div style="background:#fafafa;padding:16px 28px;font-size:12px;line-height:1.5;color:#9ca3af;text-align:center">${pie}</div>
 </div>
</div></body></html>`;

function correoAcceso(nombre, clave, jurado, cierre) {
  const paso = (n, t, s, izq, der, activo) => `<td width="33%" style="vertical-align:top;text-align:center;padding:0"><table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="margin-bottom:10px"><tr><td style="vertical-align:middle"><div style="height:2px;background:${izq ? "#e5e5e5" : "transparent"}"></div></td><td width="32" style="width:32px"><div style="width:32px;height:32px;border-radius:50%;background:${activo ? "#0a0a0a" : "#f3f3f3"};color:${activo ? "#fff" : "#737373"};font-size:13px;font-weight:700;line-height:32px;text-align:center">${n}</div></td><td style="vertical-align:middle"><div style="height:2px;background:${der ? "#e5e5e5" : "transparent"}"></div></td></tr></table><div style="font-size:13px;font-weight:700;color:#0a0a0a;line-height:1.35">${t}</div><div style="font-size:12px;color:#737373;margin-top:4px;line-height:1.4">${s}</div></td>`;
  return marco("Concurso de proyectos 2026", "cc-reloj.png", `   <h1 style="margin:0 0 10px;text-align:center;font-size:26px;line-height:1.25;color:#0a0a0a">Hola, ${esc(nombre)}</h1>
   <p style="margin:0 auto 24px;max-width:400px;text-align:center;font-size:15px;line-height:1.6;color:#4b5563">${jurado ? "Ya puedes entrar como jurado al" : "Ya puedes presentar tu proyecto en el"} <b style="color:#0a0a0a">Concurso de proyectos 2026</b>. Entra a Rabbit con esta contraseña:</p>
   <div style="background:#fffaf0;border:1px solid #f0d27a;border-radius:14px;padding:18px;text-align:center">
    <p style="margin:0 0 6px;font-size:12px;color:#8a6300;font-weight:700;letter-spacing:.06em;text-transform:uppercase">Tu contraseña</p>
    <p style="margin:0;font-size:30px;font-weight:800;letter-spacing:6px;color:#0a0a0a;font-family:'SFMono-Regular',Consolas,monospace">${esc(clave)}</p>
   </div>
   <div style="text-align:center;margin:26px 0 8px">
    <a href="${PANEL}/login?concurso" style="display:inline-block;background:#0a0a0a;color:#ffffff;text-decoration:none;font-weight:700;font-size:15px;padding:15px 34px;border-radius:14px">Entrar al concurso</a>
   </div>
   <p style="margin:30px 0 16px;text-align:center;font-size:13px;font-weight:700;letter-spacing:.06em;text-transform:uppercase;color:#737373">Así funciona</p>
   <table role="presentation" width="100%" cellpadding="0" cellspacing="0"><tr>${paso(1, "Postulas tu proyecto", "Hasta el " + fechaCorta(cierre), false, true, true)}${paso(2, "Gerencia califica", "Fecha por definir", true, true, false)}${paso(3, "Se anuncia el ganador", "Fecha por definir", true, false, false)}</tr></table>`, "No compartas tu contraseña. Marketing | iPartner");
}

const quien = (f) => `${esc(corto(f.nombre, f.apellido))} | ${esc(f.area)}`;
function correoFinalistas(lista) {
  const filas = ["A", "B"].map((t, n) => {
    const l = lista.filter((f) => f.tipo === t);
    if (!l.length) return "";
    return `<tr><td style="padding:${n ? 10 : 0}px 0 10px;font-size:12px;font-weight:700;letter-spacing:.06em;text-transform:uppercase;color:#8a6300">${TIPO[t]}</td></tr>` + l.map((f) => `<tr><td style="padding:0 0 10px"><table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background:#fffbea;border:1px solid #f0d27a;border-radius:14px"><tr>
<td width="54" style="padding:14px 0 14px 14px;vertical-align:middle">${foto(f.nombre, 44)}</td>
<td style="padding:14px;vertical-align:middle"><div style="font-size:15px;font-weight:700;color:#0a0a0a;line-height:1.3">${esc(f.proyecto)}</div><div style="font-size:13px;color:#737373;margin-top:3px">${quien(f)}</div></td></tr></table></td></tr>`).join("");
  }).join("");
  return marco("Finalistas del Concurso de proyectos 2026", "cc-estrella.png", `   <h1 style="margin:0 0 10px;text-align:center;font-size:26px;line-height:1.25;color:#0a0a0a">¡Ya tenemos finalistas!</h1>
   <p style="margin:0 auto 26px;max-width:400px;text-align:center;font-size:15px;line-height:1.6;color:#4b5563"><b style="color:#0a0a0a">¡Muchas gracias a todos por participar!</b><br>Cada proyecto nos ayuda a mejorar iPartner. Estos son los finalistas del concurso:</p>
   <table role="presentation" width="100%" cellpadding="0" cellspacing="0">${filas}</table>
   <div style="margin-top:18px;padding:16px;border-radius:14px;background:#f5f5f5;text-align:center">
    <div style="font-size:14px;color:#4b5563;line-height:1.5">Los finalistas presentarán su proyecto<br>en la final. Te avisaremos la fecha.</div>
   </div>`, "Marketing | iPartner");
}
function correoGanador(lista) {
  const tarjetas = ["A", "B"].map((t) => lista.filter((f) => f.tipo === t).map((f) => `   <div style="text-align:center;padding:22px 20px;border-radius:18px;background:#fffbea;border:1px solid #f0d27a;margin-bottom:12px">
    <div style="font-size:12px;font-weight:700;letter-spacing:.06em;text-transform:uppercase;color:#8a6300;margin-bottom:12px">${TIPO[t]}</div>
    <table role="presentation" cellpadding="0" cellspacing="0" align="center" style="margin:0 auto 12px"><tr><td style="border:4px solid #ffffff;border-radius:50%">${foto(f.nombre, 68)}</td></tr></table>
    <div style="font-size:18px;font-weight:800;color:#0a0a0a;line-height:1.3">${esc(f.proyecto)}</div>
    <div style="font-size:14px;color:#5a4300;margin-top:6px">${quien(f)}</div>
   </div>`).join("\n")).join("\n");
  return marco("Ganadores del Concurso de proyectos 2026", "cc-copa.png", `   <h1 style="margin:0 0 10px;text-align:center;font-size:26px;line-height:1.25;color:#0a0a0a">¡Tenemos ganadores!</h1>
   <p style="margin:0 auto 26px;max-width:400px;text-align:center;font-size:15px;line-height:1.6;color:#4b5563">Estos son los ganadores del<br><b style="color:#0a0a0a">Concurso de proyectos 2026</b>.</p>
${tarjetas}
   <p style="margin:14px 0 0;text-align:center;font-size:14px;line-height:1.6;color:#737373">Gracias a todos los que presentaron su proyecto.</p>`, "Marketing | iPartner");
}

async function enviar(para, asunto, html) {
  try {
    const r = await fetch(CORREO_URL, { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify({ clave: CORREO_CLAVE, para, asunto, html }) });
    return (await r.text()).trim() === "ok";
  } catch (_e) { return false; }
}
// De 5 en 5 para no saturar el Apps Script. Devuelve cuántos salieron bien.
async function enLotes(items, fn) {
  let ok = 0;
  for (let i = 0; i < items.length; i += 5) ok += (await Promise.all(items.slice(i, i + 5).map(fn))).filter(Boolean).length;
  return ok;
}

async function manejar(req) {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });
  const { accion, id, clave } = await req.json().catch(() => ({}));
  const { data: cfg } = await sb.from("cc_config").select("*").eq("id", 1).single();
  if (!cfg) return resp({ error: "Falta configurar el concurso" }, 500);

  if (accion === "acceso") {
    const token = (req.headers.get("Authorization") || "").replace(/^Bearer\s+/i, "");
    const { data: u } = await sb.auth.getUser(token);
    const { data: yo } = u?.user ? await sb.from("perfiles").select("rol, admin_personas, activa").eq("id", u.user.id).single() : { data: null };
    if (!yo || !yo.activa || !(yo.rol === "jefa" || yo.admin_personas)) return resp({ error: "Sin permiso" }, 403);
    let q = sb.from("cc_accesos").select("perfil, clave, correo_at, perfiles!inner(nombre, usuario, correo, activa)").eq("perfiles.activa", true);
    q = id ? q.eq("perfil", id) : q.is("correo_at", null);
    const { data: filas, error } = await q;
    if (error) return resp({ error: error.message }, 500);
    const enviados = await enLotes(filas || [], async (f) => {
      const p = f.perfiles;
      const ok = await enviar(p.correo, "Tu contraseña para el Concurso de proyectos 2026", correoAcceso(p.nombre, f.clave, ["mario", "manuel"].includes(p.usuario), cfg.cierre));
      if (ok) await sb.from("cc_accesos").update({ correo_at: new Date().toISOString() }).eq("perfil", f.perfil);
      return ok;
    });
    return resp({ ok: true, enviados, fallidos: (filas || []).length - enviados });
  }

  if (accion === "finalistas" || accion === "ganador") {
    const { data: a } = await sb.rpc("cc_auth", { p_id: id, p_clave: clave });
    const { data: jur } = a === "ok" ? await sb.rpc("cc_es_jurado", { p: id }) : { data: false };
    if (!jur) return resp({ error: "Sin permiso" }, 403);
    const fin = accion === "finalistas", col = fin ? "correo_finalistas" : "correo_ganadores", ids = fin ? cfg.finalistas : cfg.ganadores;
    if (!ids || !ids.length) return resp({ error: "Aún no se revela" }, 400);
    // Se marca antes de enviar: si dos jurados lo piden a la vez, solo sale una vez
    const { data: marca } = await sb.from("cc_config").update({ [col]: new Date().toISOString() }).eq("id", 1).is(col, null).select("id");
    if (!marca || !marca.length) return resp({ ok: true, enviados: 0, ya: true });
    const { data: fichas } = await sb.rpc("cc_fichas", { ids });
    const { data: gente } = await sb.from("perfiles").select("correo").eq("activa", true);
    const html = fin ? correoFinalistas(fichas || []) : correoGanador(fichas || []);
    const asunto = fin ? "Finalistas del Concurso de proyectos 2026" : "Ganadores del Concurso de proyectos 2026";
    const enviados = await enLotes(gente || [], (g) => enviar(g.correo, asunto, html));
    if (!enviados) { await sb.from("cc_config").update({ [col]: null }).eq("id", 1); return resp({ error: "No se pudo enviar" }, 500); }
    return resp({ ok: true, enviados, fallidos: (gente || []).length - enviados });
  }
  return resp({ error: "Acción no válida" }, 400);
}
Deno.serve(manejar);
