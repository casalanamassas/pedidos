/* Camada de dados da Casa Lana: usa o Supabase quando configurado,
   senão roda em "modo demonstração" (dados só neste navegador). */
(function () {
  const C = window.CASA_LANA;
  const demo = !C.supabaseUrl || !C.supabaseAnonKey;
  const sb = demo ? null : window.supabase.createClient(C.supabaseUrl, C.supabaseAnonKey);

  const PRODUTOS_DEMO = [
    { id: "frango", nome: "Lasanha de Frango", descricao: "Receita da Chef, feita artesanalmente. Do freezer direto ao forno.", peso_g: 650, preco: 39.9, ativo: true, ordem: 1 },
    { id: "carne", nome: "Lasanha à Bolonhesa", descricao: "Receita da Chef, feita artesanalmente. Do freezer direto ao forno.", peso_g: 650, preco: 39.9, ativo: true, ordem: 2 },
    { id: "quatro-queijos", nome: "Lasanha 4 Queijos", descricao: "Gorgonzola, provolone, parmesão e mussarela. Receita da Chef.", peso_g: 650, preco: 39.9, ativo: true, ordem: 3, selo: "Novidade" }
  ];
  const FAIXAS_DEMO = [
    { ate_km: 2, valor: 5 }, { ate_km: 4, valor: 7 }, { ate_km: 6, valor: 9 },
    { ate_km: 8, valor: 12 }, { ate_km: 12, valor: 15 }
  ];

  const ls = {
    get(k, d) { try { const v = JSON.parse(localStorage.getItem(k)); return v == null ? d : v; } catch (e) { return d; } },
    set(k, v) { try { localStorage.setItem(k, JSON.stringify(v)); } catch (e) {} }
  };
  const ok = (r) => { if (r.error) throw r.error; return r.data; };
  const r2 = (n) => Math.round(n * 100) / 100;

  function freteDe(distKm, tipo, faixas) {
    if (tipo === "retirada") return 0;
    if (distKm == null) return null;
    const f = [...faixas].sort((a, b) => a.ate_km - b.ate_km).find((x) => distKm <= Number(x.ate_km));
    return f ? Number(f.valor) : null; // null = fora da área: frete a combinar
  }

  function distanciaKm(a, b) {
    const R = 6371, rad = (x) => (x * Math.PI) / 180;
    const dLat = rad(b.lat - a.lat), dLng = rad(b.lng - a.lng);
    const h = Math.sin(dLat / 2) ** 2 + Math.cos(rad(a.lat)) * Math.cos(rad(b.lat)) * Math.sin(dLng / 2) ** 2;
    return 2 * R * Math.asin(Math.sqrt(h)) * (C.fatorRota || 1.3);
  }

  // Monta itens, subtotal, frete e total (no Supabase o banco recalcula tudo por segurança)
  function calcular(pedido, produtos, faixas, manterFrete) {
    let subtotal = 0;
    const itens = pedido.itens.map((i) => {
      const p = produtos.find((x) => x.id === i.produto);
      subtotal += p.preco * i.qtd;
      return { produto: p.id, nome: p.nome, peso_g: p.peso_g, preco: Number(p.preco), qtd: i.qtd };
    });
    const frete = manterFrete ? pedido.frete : freteDe(pedido.distancia_km, pedido.tipo_entrega, faixas);
    return { ...pedido, itens, subtotal: r2(subtotal), frete, total: r2(subtotal + (frete || 0)) };
  }

  function codigo() {
    const id = (crypto.randomUUID && crypto.randomUUID()) ||
      "xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx".replace(/[xy]/g, (c) => { const r = (Math.random() * 16) | 0; return (c === "x" ? r : (r & 3) | 8).toString(16); });
    return id;
  }

  window.DB = {
    demo, freteDe, distanciaKm, calcular,

    async produtos(somenteAtivos) {
      let lista;
      if (demo) lista = ls.get("cl_produtos", PRODUTOS_DEMO);
      else lista = ok(await sb.from("produtos").select("*").order("ordem"));
      lista = lista.map((p) => ({ ...p, preco: Number(p.preco) }));
      return somenteAtivos ? lista.filter((p) => p.ativo) : lista;
    },

    async faixas() {
      if (demo) return ls.get("cl_faixas", FAIXAS_DEMO);
      return ok(await sb.from("faixas_frete").select("*").order("ate_km")).map((f) => ({ ate_km: Number(f.ate_km), valor: Number(f.valor) }));
    },

    // Cria pedido. Retorna o código curto para o cliente.
    async criarPedido(p, opts = {}) {
      const id = codigo();
      const row = { ...p, id };
      if (demo) {
        const [prods, faixas] = [await this.produtos(), await this.faixas()];
        const lista = ls.get("cl_pedidos", []);
        const calc = calcular(row, prods, faixas, opts.manual);
        lista.unshift({
          ...calc, numero: lista.reduce((m, x) => Math.max(m, x.numero || 0), 0) + 1,
          criado_em: p.criado_em || new Date().toISOString(),
          status: p.status || "novo", pago: !!p.pago, origem: p.origem || "site"
        });
        ls.set("cl_pedidos", lista);
      } else {
        ok(await sb.from("pedidos").insert(row)); // sem retorno: o cliente não tem permissão de leitura
      }
      return id.slice(0, 6).toUpperCase();
    },

    // ----- Área da equipe -----
    async sessao() {
      if (demo) return { user: { email: "modo demonstração" } };
      return ok(await sb.auth.getSession()).session;
    },
    async entrar(email, senha) {
      if (demo) return true;
      ok(await sb.auth.signInWithPassword({ email, password: senha }));
      return true;
    },
    async sair() { if (!demo) await sb.auth.signOut(); },

    async listarPedidos() {
      if (demo) return ls.get("cl_pedidos", []);
      return ok(await sb.from("pedidos").select("*").order("criado_em", { ascending: false }).limit(5000));
    },

    async atualizarPedido(id, campos) {
      if (demo) {
        const lista = ls.get("cl_pedidos", []);
        const i = lista.findIndex((x) => x.id === id);
        if (i >= 0) {
          lista[i] = { ...lista[i], ...campos };
          lista[i].total = r2(lista[i].subtotal + (lista[i].frete || 0));
          ls.set("cl_pedidos", lista);
        }
        return;
      }
      ok(await sb.from("pedidos").update(campos).eq("id", id));
    },

    async excluirPedido(id) {
      if (demo) { ls.set("cl_pedidos", ls.get("cl_pedidos", []).filter((x) => x.id !== id)); return; }
      ok(await sb.from("pedidos").delete().eq("id", id));
    },

    async salvarProdutos(lista) {
      if (demo) { ls.set("cl_produtos", lista); return; }
      ok(await sb.from("produtos").upsert(lista));
    },

    async salvarFaixas(lista) {
      if (demo) { ls.set("cl_faixas", lista); return; }
      ok(await sb.from("faixas_frete").delete().gte("ate_km", 0));
      if (lista.length) ok(await sb.from("faixas_frete").insert(lista));
    },

    ouvirPedidos(callback) {
      if (demo) {
        window.addEventListener("storage", (e) => { if (e.key === "cl_pedidos") callback("mudou"); });
        return;
      }
      sb.channel("pedidos")
        .on("postgres_changes", { event: "*", schema: "public", table: "pedidos" }, (e) => callback(e.eventType))
        .subscribe();
    }
  };
})();
