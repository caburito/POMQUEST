/// Mensagens diárias calmas, maduras e objetivas para adultos com TDA, TDAH e autismo.
/// Muda automaticamente a cada dia do ano (sem infantilização nem tom punitivo).
abstract final class DailyMessages {
  static const _messages = [
    'Um passo pequeno já conta como movimento.',
    'Você não precisa resolver tudo hoje — só o próximo passo.',
    'Começar imperfeito vale mais do que esperar a hora ideal.',
    'Seu ritmo de hoje é suficiente.',
    'Menos abas abertas na cabeça, mais clareza no que importa.',
    'Se travar em uma tarefa, quebre em um passo de 2 minutos.',
    'Fazer devagar ainda é avançar.',
    'Foque no que está na sua frente; o resto pode esperar.',
    'Pausar faz parte do trabalho, não é perda de tempo.',
    'Escolha uma coisa pequena para destravar o dia.',
    'Progresso silencioso também é progresso.',
    'Tudo bem ajustar o plano no meio do caminho.',
    'Energia varia de dia para dia — respeite o seu nível hoje.',
    'Uma tarefa concluída vale mais do que dez começadas.',
    'Tire da cabeça e coloque no papel: sua memória agradece.',
    'Não existe atraso que não possa ser reorganizado com calma.',
    'Atenção é um recurso finito; proteja a sua hoje.',
    'Comece pelo passo mais simples e deixe o embalo ajudar.',
    'Concluir o essencial já é um ótimo dia.',
    'Você não precisa de motivação para começar — só de 5 minutos.',
    'Um bloco de foco de cada vez constrói resultados grandes.',
    'Se hoje estiver pesado, reduza para o mínimo viável.',
    'Organização serve para te aliviar, nunca para te cobrar.',
    'Respire fundo: escolha a primeira tarefa e ignore as outras por agora.',
    'Pequenas entregas constantes vencem maratonas exaustivas.',
    'Deixe o perfeccionismo para a revisão final.',
    'Seu tempo fica mais leve quando você decide o que NÃO fazer hoje.',
    'Cada item marcado no checklist libera espaço mental.',
    'Sem pressa, sem culpa: só o próximo passo claro.',
    'Hoje pede foco gentil, não cobrança excessiva.',
    'Feche o ciclo de uma tarefa antes de abrir a próxima.',
  ];

  static String forDay(DateTime day) {
    final dayOfYear =
        day.difference(DateTime(day.year, 1, 1)).inDays.abs();
    return _messages[dayOfYear % _messages.length];
  }
}
