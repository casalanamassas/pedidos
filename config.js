/* =========================================================
   CASA LANA — CONFIGURAÇÕES
   Este é o único arquivo que você precisa editar.
   ========================================================= */
window.CASA_LANA = {
  // 1) Supabase (banco de dados). Deixe vazio para testar em "modo demonstração".
  //    Pegue em: Supabase > Project Settings > API
  supabaseUrl: "https://irtdodwkegdaxcbicidc.supabase.co",
  supabaseAnonKey: "sb_publishable_6gDqZUo40rHTm8YaxEelBg_K5WMpvtW", // chave pública (NUNCA a secret/service_role)

  // 2) Seu WhatsApp (com 55 + DDD, só números)
  whatsapp: "5547991390480",

  // 3) Onde a lasanha sai (para calcular o frete por distância)
  //    No Google Maps: toque e segure no local > copie os números (lat, lng)
  // Rua Sete de Setembro, 500 - Santa Rita (ponto exato do Google Maps)
  cozinha: { lat: -27.0831496, lng: -48.9016076, endereco: "bairro Santa Rita, Brusque" },
  cidadePadrao: "Brusque",
  uf: "SC",

  // Ruas não são linha reta: a distância em linha reta é multiplicada por este fator
  fatorRota: 1.3,

  // 4) Entregas
  horarios: ["11h às 13h", "17h às 19h", "19h às 21h"],
  horaLimiteMesmoDia: 15,   // pedidos depois desta hora só entregam a partir de amanhã
  diasSemEntrega: [],       // 0 = domingo, 1 = segunda ... 6 = sábado. Ex.: [1] = não entrega segunda
  permiteRetirada: true,

  // 5) Pagamento
  chavePix: "casalanamassas@gmail.com",           // aparece para o cliente que escolher Pix

  // 6) Aniversários
  nomeChef: "Fabricia",       // aparece na mensagem de parabéns: "A Chef Fabricia e toda a Casa Lana..."
  avisoAniversarioDias: 7,    // o painel avisa aniversários dos próximos X dias

  // 7) Data de início das vendas (usado no filtro "Desde o início" do painel)
  inicioVendas: "2026-12-05"
};
