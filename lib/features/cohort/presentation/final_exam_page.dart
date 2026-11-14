import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import '../../../core/domain/school_repository.dart';
import '../../../core/domain/record.dart';
import '../../../core/domain/catalog.dart';
import '../../../core/utils/errors.dart';
import '../../records/presentation/record_editor.dart';
import '../../academic/presentation/workflow_page.dart';
class FinalExamPage extends StatefulWidget {
  const FinalExamPage({super.key});
  @override State<FinalExamPage> createState()=>_FinalExamPageState();
}
class _FinalExamPageState extends State<FinalExamPage>{
  SchoolRecord? exam;String? error;bool busy=true;
  final repo=GetIt.I<SchoolRepository>();
  @override void initState(){super.initState();load();}
  Future<void> load()async{
    try{
      final settings=await repo.get('settings','general');
      final rows=await repo.list('exams',year:settings?.text('currentYearId'),limit:200);
      if(mounted)setState((){exam=rows.records.where((r)=>!r.archived).firstOrNull;busy=false;error=null;});
    }catch(e){if(mounted)setState((){error=friendlyError(e);busy=false;});}
  }
  Future<void> edit()async{
    final data=await showDialog<Map<String,dynamic>>(context:context,builder:(_)=>RecordEditor(module:moduleFor('exams'),record:exam));
    if(data==null)return;
    setState(()=>busy=true);
    try{await repo.save('exams',exam?.id??'final_exam',data);await load();}
    catch(e){if(mounted)setState((){error=friendlyError(e);busy=false;});}
  }
  @override Widget build(BuildContext context)=>Column(children:[
    Padding(padding:const EdgeInsets.all(20),child:Wrap(spacing:16,runSpacing:12,crossAxisAlignment:WrapCrossAlignment.center,children:[
      Text('امتحان نهاية الدفعة',style:Theme.of(context).textTheme.titleLarge),
      if(!busy)OutlinedButton(onPressed:edit,child:Text(exam==null?'إضافة موعد الامتحان والدرجة النهائية':'تعديل بيانات الامتحان')),
      if(error!=null)Text(error!),
    ])),
    if(busy)const LinearProgressIndicator(),
    if(!busy&&exam==null)const Padding(padding:EdgeInsets.all(24),child:Text('عندما يتحدد الامتحان، أضف موعده ودرجته النهائية هنا. لا تحتاج إنشاء فصول أو أعوام دراسية.')),
    if(!busy&&exam!=null)Expanded(child:WorkflowPage(key:ValueKey(exam!.data['updatedAt']),initialMode:'exam',initialId:exam!.id)),
  ]);
}
