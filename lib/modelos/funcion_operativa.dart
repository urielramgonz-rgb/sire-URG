/// Funciones y habilitaciones operativas que Central asigna al personal.
enum FuncionOperativa {
  maquinista('Maquinista'),
  bombero('Bombero'),
  aspirante('Aspirante'),
  cadete('Cadete'),
  radioperador('Radioperador'),
  combatienteForestal('Combatiente forestal');

  const FuncionOperativa(this.etiqueta);

  final String etiqueta;

  @override
  String toString() => etiqueta;
}
