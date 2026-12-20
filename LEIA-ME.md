# Casa Lana — Sistema de Pedidos

Instagram → WhatsApp → página de pedido → pedido cai no seu painel e no seu WhatsApp.

| Arquivo | Para que serve |
|---|---|
| `index.html` | Página onde o cliente faz o pedido |
| `painel.html` | Seu painel: pedidos, produção, clientes, aniversariantes, preços e frete |
| `config.js` | **Único arquivo que você edita** (WhatsApp, local da cozinha, horários, Pix, Supabase) |
| `supabase.sql` | Cria o banco de dados (roda uma vez) |
| `supabase-aniversarios.sql` | Liga o aviso diário de aniversários no seu WhatsApp (Passo 5) |
| `img/` | Logo, emblema e ícones (suba a pasta junto no GitHub) |
| `db.js`, `estilo.css` | Não precisa mexer |

> **Já tinha rodado o `supabase.sql` antes?** Rode de novo: ele adiciona a Lasanha 4 Queijos, renomeia Carne para Bolonhesa e **não mexe** nos preços que você já ajustou no painel.

---

## Passo 0 — Testar agora (5 min)
Abra o `index.html` no navegador do computador, faça um pedido de teste e depois abra o `painel.html`.
Sem o Supabase configurado, tudo roda em **modo demonstração** (os dados ficam só naquele navegador).

---

## Passo 1 — Banco de dados (Supabase, grátis) · 15 min
1. Crie uma conta em **supabase.com** → **New project** (nome: `casa-lana`, região: São Paulo).
2. Abra o arquivo `supabase.sql`, troque `SEU-EMAIL@gmail.com` (última linha) pelo seu e-mail. Para sua mãe também acessar, copie a linha e coloque o e-mail dela.
3. No Supabase: **SQL Editor → New query** → cole o arquivo inteiro → **Run**.
4. **Authentication → Users → Add user → Create new user**: seu e-mail + uma senha. Marque *Auto Confirm User*. Repita para sua mãe.
5. **Authentication → Sign In / Providers** → desligue **Allow new users to sign up** (ninguém mais consegue criar conta).
6. **Project Settings → API** (ou *API Keys*): copie a **Project URL** e a chave **publishable / anon**.
   ⚠️ Nunca use a chave *secret* / *service_role* — ela fica escondida.

## Passo 2 — Configurar (`config.js`) · 5 min
- `supabaseUrl` e `supabaseAnonKey`: cole o que copiou.
- `whatsapp`: número que recebe os pedidos (já está o 47 99139-0480; troque se for outro).
- `nomeChef`: nome que aparece na mensagem de parabéns.
- `cozinha`: no Google Maps, toque e segure em cima da casa onde a lasanha sai → aparecem dois números (ex.: `-27.0977, -48.9175`) → cole em `lat` e `lng`. É daqui que o frete é calculado.
- `horarios`, `horaLimiteMesmoDia`, `diasSemEntrega`, `chavePix`: ajuste ao seu jeito.

## Passo 3 — Colocar no ar (GitHub Pages, grátis) · 10 min
1. Crie uma conta em **github.com** (ex.: usuário `casalanaoficial`).
2. **+ → New repository** → nome `pedidos` → **Public** → Create.
3. Clique em **uploading an existing file** → arraste **todos os arquivos** desta pasta → **Commit changes**.
4. **Settings → Pages** → *Source: Deploy from a branch* → Branch **main** / pasta **/(root)** → Save.
5. Em 1–2 minutos o site fica em:
   - Pedidos: `https://SEU-USUARIO.github.io/pedidos/`
   - Painel: `https://SEU-USUARIO.github.io/pedidos/painel.html` (salve na tela inicial do celular)

Para mudar algo depois (ex.: horários): abra o arquivo no GitHub → ícone de lápis → edite → Commit.
Preços, sabores e frete você muda direto no **painel → Ajustes**, sem mexer em código.

## Passo 4 — WhatsApp e Instagram · 10 min
**Link do Instagram (bio):**
`https://wa.me/5547SEUNUMERO?text=Oi!%20Quero%20fazer%20um%20pedido%20🍝`

**WhatsApp Business → Ferramentas comerciais → Mensagem de saudação** (ative e envie para "todos"):
> Oi! Que bom ter você aqui na Casa Lana 🍝
> Para fazer seu pedido rapidinho, é só tocar no link:
> https://SEU-USUARIO.github.io/pedidos/
> Você escolhe as lasanhas, o horário de entrega e já vê o frete. Qualquer dúvida, é só chamar!

A saudação só dispara para contato novo ou quem não falou com você há 14 dias. Para os outros, crie uma **Resposta rápida** `/pedido` com o mesmo texto.

> 💡 Dica de vendas: cada passo a mais perde clientes. Teste também colocar o link da página **direto na bio** — o pedido chega no seu WhatsApp do mesmo jeito.

## Passo 5 — Aviso de aniversário no seu WhatsApp · 10 min
Todo dia às 8h você recebe uma mensagem assim (só nos dias em que tem aniversário):
> 🎂 *Casa Lana — aniversários*
> *HOJE:* • Maria Souza — (47) 99999-8888
> *Próximos dias* (prepare o mimo): • 14/12 (em 2 dias) — João Silva

1. No celular que vai **receber** o aviso, salve o contato **+34 621 34 34 03** (CallMeBot, serviço gratuito).
2. Mande para ele no WhatsApp: `I allow callmebot to send me messages`
3. Ele responde com sua **apikey** (um número). Se não chegar em 2 minutos, tente de novo no dia seguinte. Se o número acima não responder, confira o número atual em callmebot.com.
4. Abra `supabase-aniversarios.sql`, troque `SUA-APIKEY` pela sua chave (e o número, se o aviso for para outro celular). Em `painel_url` você pode colocar o link do painel entre aspas simples.
5. Supabase → **SQL Editor** → cole o arquivo → **Run**.
6. Para testar na hora: rode `select public.avisar_aniversarios();` no SQL Editor.

Para avisar com mais antecedência, mude `dias_antes` (padrão: 3 dias).
Além do WhatsApp, o **painel** mostra no topo os aniversários dos próximos 7 dias, com botão de parabéns pronto.

---

## Como funciona no dia a dia
1. Cliente preenche a página → o pedido é salvo e abre o WhatsApp com o resumo pronto para enviar a você.
2. No painel, o pedido chega com **bip** e aparece como 🆕 Novo.
3. Botão **WhatsApp** do card já abre a mensagem de confirmação para o cliente.
4. Mude o status: Confirmado → Em preparo → Saiu → Entregue. Marque **Pago** quando receber.
5. Aba **Produção**: quantas lasanhas de cada sabor fazer por dia.
6. Aba **Clientes**: quem mais compra e os **aniversariantes do mês** com mensagem de parabéns pronta.
7. **Exportar planilha**: baixa tudo em CSV (abre no Excel/Google Planilhas).

**Vendas desde 05/12:** use **+ Pedido manual** e coloque a data real de cada pedido.

## Frete
- Calculado pela distância da cozinha até o endereço (CEP preenche o endereço; o botão 📍 usa o GPS do cliente, mais preciso).
- Faixas iniciais (ajuste em Ajustes): até 2 km R$ 5 · 4 km R$ 7 · 6 km R$ 9 · 8 km R$ 12 · 12 km R$ 15. Acima disso, ou se o endereço não for achado no mapa, o pedido entra com **frete a combinar** e você define no painel.
- A distância é estimada (linha reta × 1,3). Se notar que está cobrando pouco ou muito, ajuste as faixas ou o `fatorRota`.

## Segurança
- O preço e o frete são recalculados pelo banco — ninguém consegue alterar o valor pelo navegador.
- Só os e-mails da tabela `equipe` veem os pedidos. Clientes só conseguem **criar** pedidos.
- Para adicionar alguém depois: SQL Editor → `insert into equipe (email) values ('email@exemplo.com');` + criar o usuário em Authentication.
