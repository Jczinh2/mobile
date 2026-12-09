import 'package:flutter/material.dart';
class Brasil extends StatefulWidget {
  const Brasil({super.key});
  @override State<Brasil> createState() => _BrasilState();
}
class _BrasilState extends State<Brasil> {
  int tab=0; bool online=false; String vehicle='Moto', payment='Pix';
  final origin=TextEditingController(), destination=TextEditingController(), distance=TextEditingController(text:'5'), minutes=TextEditingController(text:'10');
  double moto=1.5, car=2, commission=15;
  final List<Trip> trips=[];
  Trip? get active => trips.where((t)=>t.status<3).firstOrNull;
  double get km => double.tryParse(distance.text.replaceAll(',','.')) ?? 0;
  double get min => double.tryParse(minutes.text.replaceAll(',','.')) ?? 0;
  double get price => vehicle=='Moto' ? (3+km*moto+min*.15).clamp(5, double.infinity).toDouble() : (5+km*car+min*.25).clamp(8,double.infinity).toDouble();
  String money(double n)=>'R\$ ${n.toStringAsFixed(2).replaceAll('.',',')}';
  @override void dispose(){for(final c in [origin,destination,distance,minutes]){c.dispose();}super.dispose();}
  Widget field(String label,TextEditingController c,{bool numeric=false})=>Padding(padding:const EdgeInsets.only(bottom:12),child:TextField(controller:c,keyboardType:numeric?const TextInputType.numberWithOptions(decimal:true):TextInputType.text,decoration:InputDecoration(labelText:label,border:const OutlineInputBorder()),onChanged:(_)=>setState((){})));
  Widget action(String label,VoidCallback? fn)=>Padding(padding:const EdgeInsets.symmetric(vertical:5),child:FilledButton(onPressed:fn,child:Text(label)));
  Widget info(Trip t)=>Card(child:ListTile(title:Text('${t.vehicle} • ${money(t.price)}'),subtitle:Text('${t.origin} → ${t.destination}\n${t.payment} • ${['Aguardando motorista','Motorista a caminho','Em andamento','Concluída','Cancelada'][t.status]}')));
  List<Widget> passenger(){final t=active;return [const Text('Para onde vamos?',style:TextStyle(fontSize:26,fontWeight:FontWeight.bold)),if(t==null)...[field('Embarque',origin),field('Destino',destination),field('Distância estimada (km)',distance,numeric:true),field('Tempo estimado (min)',minutes,numeric:true),DropdownButtonFormField<String>(value:vehicle,items:['Moto','Carro'].map((v)=>DropdownMenuItem(value:v,child:Text('Brasil $v'))).toList(),onChanged:(v)=>setState(()=>vehicle=v!)),DropdownButtonFormField<String>(value:payment,items:['Pix','Dinheiro','Cartão'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v)=>setState(()=>payment=v!)),Text('Estimativa: ${money(price)}',style:const TextStyle(fontSize:24)),action('Solicitar corrida',origin.text.trim().isEmpty||destination.text.trim().isEmpty||!km.isFinite||!min.isFinite||km<=0||min<0?null:()=>setState(()=>trips.add(Trip(origin.text,destination.text,vehicle,payment,price,commission))) )]else...[info(t),if(t.status<2)action('Cancelar corrida',()=>setState(()=>t.status=4))],const Text('Histórico'),...trips.reversed.map(info)];}
  List<Widget> driver(){final t=active;final earnings=trips.where((t)=>t.status==3).fold<double>(0,(s,t)=>s+t.price*(1-t.commission/100));return [SwitchListTile(title:const Text('Disponível para corridas'),value:online,onChanged:t!=null&&t.status>0?null:(v)=>setState(()=>online=v)),Text('Ganhos simulados: ${money(earnings)}',style:const TextStyle(fontSize:24)),if(online&&t!=null)...[info(t),action(['Aceitar corrida','Confirmar embarque','Finalizar corrida'][t.status],()=>setState(()=>t.status++))]else const Text('Nenhuma solicitação disponível.')];}
  List<Widget> admin(){final completed=trips.where((t)=>t.status==3);return [Text('Corridas: ${trips.length}'),Text('Concluídas: ${completed.length}'),Text('Receita simulada: ${money(completed.fold<double>(0,(s,t)=>s+t.price*t.commission/100))}'),Text('Comissão: ${commission.round()}%'),Slider(value:commission,min:0,max:30,divisions:30,onChanged:(v)=>setState(()=>commission=v)),Text('Moto por km: ${money(moto)}'),Slider(value:moto,min:0.5,max:5,divisions:45,onChanged:(v)=>setState(()=>moto=v)),Text('Carro por km: ${money(car)}'),Slider(value:car,min:0.5,max:5,divisions:45,onChanged:(v)=>setState(()=>car=v)),...trips.reversed.map(info)];}
  @override Widget build(BuildContext context)=>MaterialApp(debugShowCheckedModeBanner:false,title:'Brasil Mobilidade',theme:ThemeData(colorScheme:ColorScheme.fromSeed(seedColor:const Color(0xff19ce70),brightness:Brightness.dark),scaffoldBackgroundColor:const Color(0xff101713),useMaterial3:true),home:Scaffold(appBar:AppBar(title:const Text('Brasil Mobilidade')),body:SafeArea(child:ListView(padding:const EdgeInsets.all(20),children:[const Text('Teófilo Otoni • MG'),const Text('DEMONSTRAÇÃO LOCAL — sem GPS ou pagamentos reais'),const SizedBox(height:20),...[passenger,driver,admin][tab]()])),bottomNavigationBar:NavigationBar(selectedIndex:tab,onDestinationSelected:(i)=>setState(()=>tab=i),destinations:const [NavigationDestination(icon:Icon(Icons.person),label:'Passageiro'),NavigationDestination(icon:Icon(Icons.directions_car),label:'Motorista'),NavigationDestination(icon:Icon(Icons.admin_panel_settings),label:'Admin')])));
}
class Trip {final String origin,destination,vehicle,payment;final double price,commission;int status=0;Trip(this.origin,this.destination,this.vehicle,this.payment,this.price,this.commission);}

class DemoButton extends StatelessWidget {
  const DemoButton({super.key});

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () => Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => Scaffold(
          appBar: AppBar(title: const Text('Demonstração local')),
          body: const Brasil(),
        ),
      ),
    ),
    child: const Text('Abrir demonstração local'),
  );
}
