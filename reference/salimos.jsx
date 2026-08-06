import { useState, useEffect, useCallback, useRef } from "react";
import { DoorOpen, Copy, LogOut, Users, Check, Loader2 } from "lucide-react";

// Umbral de inactividad para considerar a alguien "ausente".
// En una app real esto sería ~15-20 min; acá lo bajamos para poder probarlo.
const AWAY_THRESHOLD_MS = 45 * 1000;
const HEARTBEAT_MS = 8 * 1000;
const POLL_MS = 2500;

function makeCode() {
  const chars = "ABCDEFGHJKMNPQRSTUVWXYZ23456789";
  let s = "";
  for (let i = 0; i < 5; i++) s += chars[Math.floor(Math.random() * chars.length)];
  return s;
}

function makeId() {
  return "dev_" + Math.random().toString(36).slice(2, 11);
}

async function getRoom(code) {
  try {
    const res = await window.storage.get(`room:${code}`, true);
    return res ? JSON.parse(res.value) : null;
  } catch {
    return null;
  }
}

async function setRoom(code, room) {
  await window.storage.set(`room:${code}`, JSON.stringify(room), true);
}

export default function Salimos() {
  const [identity, setIdentity] = useState(null); // {deviceId, name}
  const [room, setRoomState] = useState(null);
  const [screen, setScreen] = useState("landing"); // landing | room
  const [nameInput, setNameInput] = useState("");
  const [codeInput, setCodeInput] = useState("");
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);
  const [copied, setCopied] = useState(false);
  const [now, setNow] = useState(Date.now());
  const pollRef = useRef(null);
  const heartbeatRef = useRef(null);
  const tickRef = useRef(null);

  // Cargar identidad guardada (para reconexión automática)
  useEffect(() => {
    (async () => {
      try {
        const res = await window.storage.get("identity", false);
        if (res) {
          const parsed = JSON.parse(res.value);
          setIdentity(parsed);
          if (parsed.roomCode) {
            const r = await getRoom(parsed.roomCode);
            if (r && r.members[parsed.deviceId]) {
              setRoomState(r);
              setScreen("room");
            }
          }
        }
      } catch {
        // sin identidad previa, arranca en landing
      }
    })();
  }, []);

  const saveIdentity = async (id) => {
    setIdentity(id);
    await window.storage.set("identity", JSON.stringify(id), false);
  };

  // Reloj para recalcular estados activo/ausente
  useEffect(() => {
    tickRef.current = setInterval(() => setNow(Date.now()), 1000);
    return () => clearInterval(tickRef.current);
  }, []);

  // Polling de la sala compartida
  useEffect(() => {
    if (screen !== "room" || !room) return;
    pollRef.current = setInterval(async () => {
      const r = await getRoom(room.code);
      if (r) setRoomState(r);
    }, POLL_MS);
    return () => clearInterval(pollRef.current);
  }, [screen, room?.code]);

  // Heartbeat: avisa que este dispositivo sigue conectado
  const sendHeartbeat = useCallback(async () => {
    if (!identity || !room) return;
    const r = await getRoom(room.code);
    if (!r || !r.members[identity.deviceId]) return;
    r.members[identity.deviceId].lastSeen = Date.now();
    await setRoom(room.code, r);
    setRoomState(r);
  }, [identity, room?.code]);

  useEffect(() => {
    if (screen !== "room") return;
    sendHeartbeat();
    heartbeatRef.current = setInterval(sendHeartbeat, HEARTBEAT_MS);
    return () => clearInterval(heartbeatRef.current);
  }, [screen, room?.code]);

  const createRoom = async () => {
    if (!nameInput.trim()) return setError("Poné tu nombre.");
    setBusy(true);
    setError("");
    const deviceId = makeId();
    const code = makeCode();
    const newRoom = {
      code,
      members: {
        [deviceId]: { name: nameInput.trim(), voted: false, lastSeen: Date.now() },
      },
    };
    await setRoom(code, newRoom);
    await saveIdentity({ deviceId, name: nameInput.trim(), roomCode: code });
    setRoomState(newRoom);
    setScreen("room");
    setBusy(false);
  };

  const joinRoom = async () => {
    const code = codeInput.trim().toUpperCase();
    if (!nameInput.trim()) return setError("Poné tu nombre.");
    if (!code) return setError("Poné el código de la sala.");
    setBusy(true);
    setError("");
    const r = await getRoom(code);
    if (!r) {
      setBusy(false);
      return setError("No existe una sala con ese código.");
    }
    const deviceId = makeId();
    r.members[deviceId] = { name: nameInput.trim(), voted: false, lastSeen: Date.now() };
    await setRoom(code, r);
    await saveIdentity({ deviceId, name: nameInput.trim(), roomCode: code });
    setRoomState(r);
    setScreen("room");
    setBusy(false);
  };

  const toggleVote = async () => {
    if (!identity || !room) return;
    const r = await getRoom(room.code);
    if (!r || !r.members[identity.deviceId]) return;
    r.members[identity.deviceId].voted = !r.members[identity.deviceId].voted;
    r.members[identity.deviceId].lastSeen = Date.now();
    await setRoom(room.code, r);
    setRoomState(r);
  };

  const leaveRoom = async () => {
    if (identity && room) {
      const r = await getRoom(room.code);
      if (r && r.members[identity.deviceId]) {
        delete r.members[identity.deviceId];
        await setRoom(room.code, r);
      }
    }
    await window.storage.delete("identity", false).catch(() => {});
    setIdentity(null);
    setRoomState(null);
    setScreen("landing");
    setNameInput("");
    setCodeInput("");
  };

  const copyCode = () => {
    if (!room) return;
    navigator.clipboard?.writeText(room.code);
    setCopied(true);
    setTimeout(() => setCopied(false), 1500);
  };

  // ---- Derivados de estado de la sala ----
  const members = room ? Object.entries(room.members) : [];
  const withStatus = members.map(([id, m]) => ({
    id,
    ...m,
    away: now - m.lastSeen > AWAY_THRESHOLD_MS,
  }));
  const active = withStatus.filter((m) => !m.away);
  const ready = active.length > 0 && active.every((m) => m.voted);
  const me = identity ? withStatus.find((m) => m.id === identity.deviceId) : null;

  // ---------------- LANDING ----------------
  if (screen === "landing") {
    return (
      <div className="min-h-screen bg-[#120f1c] flex items-center justify-center p-6 font-[system-ui]">
        <div className="w-full max-w-sm">
          <div className="flex items-center gap-3 mb-8 justify-center">
            <DoorOpen className="text-[#8B5CF6]" size={30} strokeWidth={1.75} />
            <h1
              className="text-3xl font-bold tracking-tight bg-clip-text text-transparent"
              style={{ backgroundImage: "linear-gradient(90deg, #8B5CF6, #22D3EE)" }}
            >
              Me quiero ir
            </h1>
          </div>
          <p className="text-center text-[#8B84A8] text-sm mb-8 leading-relaxed">
            Avisá cuando te quieras tomar el palo.
          </p>

          <div className="bg-[#1e1830] rounded-2xl p-5 space-y-4 border border-white/5">
            <div>
              <label className="text-xs text-[#8B84A8] uppercase tracking-wide">Tu nombre</label>
              <input
                value={nameInput}
                onChange={(e) => setNameInput(e.target.value)}
                placeholder="Cómo te ven los demás"
                className="mt-1 w-full bg-[#120f1c] text-[#F1EEFA] rounded-lg px-3 py-2.5 outline-none border border-white/10 focus:border-[#F0559C] transition-colors"
              />
            </div>

            <button
              onClick={createRoom}
              disabled={busy}
              className="w-full text-[#120f1c] font-semibold rounded-lg py-2.5 flex items-center justify-center gap-2 hover:brightness-110 transition disabled:opacity-50"
              style={{ background: "linear-gradient(90deg, #8B5CF6, #F0559C)" }}
            >
              {busy ? <Loader2 className="animate-spin" size={18} /> : "Crear grupo"}
            </button>

            <div className="flex items-center gap-3 text-[#8B84A8] text-xs">
              <div className="h-px bg-white/10 flex-1" />
              o unite a uno
              <div className="h-px bg-white/10 flex-1" />
            </div>

            <div className="flex gap-2">
              <input
                value={codeInput}
                onChange={(e) => setCodeInput(e.target.value.toUpperCase())}
                placeholder="CÓDIGO"
                maxLength={5}
                className="flex-1 bg-[#120f1c] text-[#F1EEFA] rounded-lg px-3 py-2.5 outline-none border border-white/10 focus:border-[#22D3EE] transition-colors tracking-widest text-center font-mono"
              />
              <button
                onClick={joinRoom}
                disabled={busy}
                className="bg-[#22D3EE]/15 text-[#22D3EE] font-semibold rounded-lg px-4 hover:bg-[#22D3EE]/25 transition disabled:opacity-50"
              >
                Unirme
              </button>
            </div>

            {error && <p className="text-[#FB7185] text-sm text-center">{error}</p>}
          </div>
        </div>
      </div>
    );
  }

  // ---------------- ROOM ----------------
  return (
    <div className="min-h-screen bg-[#120f1c] flex flex-col items-center p-6 font-[system-ui]">
      <div className="w-full max-w-sm flex flex-col items-center">
        {/* Código de sala */}
        <button
          onClick={copyCode}
          className="mt-2 mb-6 flex items-center gap-2 text-[#8B84A8] hover:text-[#F1EEFA] transition text-sm"
        >
          <span className="font-mono tracking-[0.3em] text-[#F1EEFA] text-base">{room?.code}</span>
          {copied ? <Check size={14} className="text-[#22D3EE]" /> : <Copy size={14} />}
        </button>

        {/* Puerta */}
        <div className="relative w-40 h-52 mb-2" style={{ perspective: "600px" }}>
          <div
            className="absolute inset-0 rounded-lg"
            style={{
              background: ready
                ? "radial-gradient(circle, rgba(240,85,156,0.4), rgba(139,92,246,0.15) 60%, transparent 75%)"
                : "transparent",
              transition: "background 0.6s ease",
            }}
          />
          <div className="absolute inset-0 flex" style={{ transformStyle: "preserve-3d" }}>
            <div
              className="w-1/2 h-full bg-gradient-to-br from-[#332a4d] to-[#1e1830] border border-white/10 rounded-l-md"
              style={{
                transformOrigin: "left center",
                transform: ready ? "rotateY(-108deg)" : "rotateY(0deg)",
                transition: "transform 1s cubic-bezier(.4,0,.2,1)",
              }}
            />
            <div
              className="w-1/2 h-full bg-gradient-to-bl from-[#332a4d] to-[#1e1830] border border-white/10 rounded-r-md"
              style={{
                transformOrigin: "right center",
                transform: ready ? "rotateY(108deg)" : "rotateY(0deg)",
                transition: "transform 1s cubic-bezier(.4,0,.2,1)",
              }}
            />
          </div>
        </div>

        <p
          className={`text-center font-semibold mb-6 transition-colors ${
            ready ? "text-[#F0559C]" : "text-[#8B84A8]"
          }`}
        >
          {ready ? "¡Listos! Todos quieren irse." : "Esperando que el grupo esté listo"}
        </p>

        {/* Miembros */}
        <div className="w-full bg-[#1e1830] rounded-2xl border border-white/5 divide-y divide-white/5 mb-6">
          <div className="flex items-center gap-2 px-4 py-2.5 text-[#8B84A8] text-xs uppercase tracking-wide">
            <Users size={13} />
            {active.length} activos · {withStatus.length - active.length} ausentes
          </div>
          {withStatus.map((m) => (
            <div key={m.id} className="flex items-center justify-between px-4 py-3">
              <div className="flex items-center gap-2.5">
                <span
                  className="w-2.5 h-2.5 rounded-full"
                  style={{
                    background: m.away ? "#4a4f5e" : m.voted ? "#F0559C" : "#22D3EE",
                    boxShadow: m.away ? "none" : `0 0 8px ${m.voted ? "#F0559C" : "#22D3EE"}`,
                  }}
                />
                <span className={`text-sm ${m.away ? "text-[#5a5f6e]" : "text-[#F1EEFA]"}`}>
                  {m.name}
                  {m.id === identity?.deviceId && " (vos)"}
                </span>
              </div>
              <span className="text-xs text-[#8B84A8]">
                {m.away ? "ausente" : m.voted ? "quiere irse" : "acá"}
              </span>
            </div>
          ))}
        </div>

        {/* Botón de voto */}
        <button
          onClick={toggleVote}
          className="w-full rounded-xl py-3.5 font-semibold text-base transition mb-3"
          style={{
            background: me?.voted ? "transparent" : "#F0559C",
            color: me?.voted ? "#F0559C" : "#120f1c",
            border: me?.voted ? "1.5px solid #F0559C" : "none",
          }}
        >
          {me?.voted ? "Ya no quiero irme" : "Me quiero ir"}
        </button>

        <button
          onClick={leaveRoom}
          className="flex items-center gap-1.5 text-[#8B84A8] hover:text-[#FB7185] transition text-sm py-2"
        >
          <LogOut size={14} />
          Salir del grupo
        </button>
      </div>
    </div>
  );
}
