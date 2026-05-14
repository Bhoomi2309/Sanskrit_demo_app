import 'dart:io';
import 'dart:typed_data';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'dart:async';
import 'package:speech_to_text/speech_to_text.dart' as stt;

const String baseUrl = "http://10.2.0.2:5000";

/// ================= API =================

Future<String> extractText(File imageFile) async {
  var request = http.MultipartRequest('POST', Uri.parse('$baseUrl/extract'));
  request.files.add(await http.MultipartFile.fromPath('image', imageFile.path));
  var response = await request.send();
  var res = await response.stream.bytesToString();
  var data = jsonDecode(res);
  return data['text'];
}

Future<String> extractTextWeb(Uint8List bytes) async {
  var request = http.MultipartRequest('POST', Uri.parse('$baseUrl/extract'));
  request.files.add(
      http.MultipartFile.fromBytes('image', bytes, filename: 'image.jpg'));
  var response = await request.send();
  var res = await response.stream.bytesToString();
  var data = jsonDecode(res);
  return data['text'];
}

/// ================= GLOBAL =================

String extractedText = "";
String translatedText = "";

Map<String, String> languages = {
  "English": "en", "Hindi": "hi", "Tamil": "ta", "Telugu": "te",
  "Kannada": "kn", "Malayalam": "ml", "Bengali": "bn", "Marathi": "mr",
  "Gujarati": "gu", "Punjabi": "pa", "Urdu": "ur", "Sanskrit": "sa",
  "French": "fr", "German": "de", "Spanish": "es", "Italian": "it",
  "Portuguese": "pt", "Russian": "ru", "Arabic": "ar",
  "Chinese (Simp.)": "zh-CN", "Chinese (Trad.)": "zh-TW",
  "Japanese": "ja", "Korean": "ko", "Dutch": "nl", "Greek": "el",
  "Turkish": "tr", "Vietnamese": "vi", "Thai": "th",
  "Indonesian": "id", "Swahili": "sw",
};

/// ================= OCR CORRECTIONS =================

const Map<String, String> _ocrFixes = {
  '|':   '।',
  '||':  '॥',
  '।।':  '॥',
  '\u200c': '',
  '\u200b': '',
  '\u00a0': ' ',
  'कष':  'क्ष',
  'जञ':  'ज्ञ',
  'षट':  'ष्ट',
  'दध':  'द्ध',
  'षपया':    'कृपया',
  'बाक्य':   'वाक्य',
  'मधुषदन':  'मधुसूदन',
  'ॅ':    'ँ',
  'भगवान': 'भगवान्',
  'कृषण':  'कृष्ण',
  'धरम':   'धर्म',
  'अरजुन':  'अर्जुन',
  'तत':  'त्त',
  'नन':  'न्न', 
  'षण':  'ष्ण',
  'रर':  'र्र',
  'सस':  'स्स',
  'शन':  'श्न',
  'मन':  'म्न',
  'गन':  'ग्न',
  'ञच':  'ञ्च',
  'ञज':  'ञ्ज',
};

/// Sanskrit character palette
const List<Map<String, String>> _palette = [
  {'l': 'ॐ', 'd': 'Om'},
  {'l': '।', 'd': 'Danda'},
  {'l': '॥', 'd': 'Double Danda'},
  {'l': 'ँ', 'd': 'Chandrabindu'},
  {'l': 'ं', 'd': 'Anusvara'},
  {'l': 'ः', 'd': 'Visarga'},
  {'l': 'ऽ', 'd': 'Avagraha'},
  {'l': '्', 'd': 'Halant'},
  {'l': 'ा', 'd': 'aa matra'},
  {'l': 'ि', 'd': 'i matra'},
  {'l': 'ी', 'd': 'ii matra'},
  {'l': 'ु', 'd': 'u matra'},
  {'l': 'ू', 'd': 'uu matra'},
  {'l': 'ृ', 'd': 'ri matra'},
  {'l': 'े', 'd': 'e matra'},
  {'l': 'ो', 'd': 'o matra'},
  {'l': 'क्ष', 'd': 'ksha'},
  {'l': 'त्र', 'd': 'tra'},
  {'l': 'ज्ञ', 'd': 'gnya'},
  {'l': 'श्र', 'd': 'shra'},
  {'l': 'द्ध', 'd': 'ddha'},
  {'l': 'द्व', 'd': 'dva'},
  {'l': 'ष्ट', 'd': 'shta'},
  {'l': 'स्त', 'd': 'sta'},
  {'l': 'न्त', 'd': 'nta'},
  {'l': 'प्र', 'd': 'pra'},
  {'l': 'ब्र', 'd': 'bra'},
  {'l': 'ट', 'd': 'Ta'},
  {'l': 'ठ', 'd': 'Tha'},
  {'l': 'ड', 'd': 'Da'},
  {'l': 'ढ', 'd': 'Dha'},
  {'l': 'ण', 'd': 'Na-retroflex'},
  {'l': 'श', 'd': 'sha'},
  {'l': 'ष', 'd': 'Sha'},
  {'l': '१', 'd': '1'},
  {'l': '२', 'd': '2'},
  {'l': '३', 'd': '3'},
  {'l': '४', 'd': '4'},
  {'l': '५', 'd': '5'},
];

String autoCorrectSanskrit(String raw) {
  String text = raw
      .replaceAll('\u200c', '')
      .replaceAll('\u200b', '')
      .replaceAll('\u00a0', ' ');
  text = text.replaceAll(RegExp(r'\|\|'), '॥');
  text = text.replaceAll(RegExp(r'\|'), '।');
  for (final e in _ocrFixes.entries) {
    text = text.replaceAll(e.key, e.value);
  }
  text = text.replaceAll(RegExp(r'\s+।'), ' ।');
  text = text.replaceAll(RegExp(r'।\s+'), '। ');
  text = text.replaceAll(RegExp(r'\s+॥'), ' ॥');
  text = text.replaceAll(RegExp(r'  +'), ' ');
  return text.trim();
}

double computeAccuracy(String original, String spoken) {
  if (original.trim().isEmpty) return 0;
  final orig = original.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  final spok = spoken.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (orig.isEmpty) return 0;
  int matched = 0;
  final copy = List<String>.from(spok);
  for (final w in orig) {
    final idx = copy.indexOf(w);
    if (idx != -1) { matched++; copy.removeAt(idx); }
  }
  return (matched / orig.length) * 100;
}

void main() => runApp(const MyApp());

/// ================= PARTICLES =================

class SanskritParticle {
  double x, y, size, speed, opacity, angle, drift;
  String letter;
  Color color;
  SanskritParticle({
    required this.x, required this.y, required this.size,
    required this.speed, required this.opacity, required this.letter,
    required this.color, required this.angle, required this.drift,
  });
}

/// ================= BG PAINTERS =================

class StartBgPainter extends CustomPainter {
  final List<SanskritParticle> particles;
  StartBgPainter(this.particles);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Rect.fromLTWH(0,0,size.width,size.height), Paint()
      ..shader = const LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,
        colors:[Color(0xFF0D0221),Color(0xFF1A0533),Color(0xFF0D1B4B)])
          .createShader(Rect.fromLTWH(0,0,size.width,size.height)));
    final rp = Paint()..color=Colors.white.withOpacity(0.03)
      ..style=PaintingStyle.stroke..strokeWidth=1;
    for (int i=1;i<=6;i++) canvas.drawCircle(
      Offset(size.width/2,size.height/2),size.width*0.12*i,rp);
    for (final p in particles) {
      final tp = TextPainter(text:TextSpan(text:p.letter,style:TextStyle(
        fontSize:p.size,color:p.color.withOpacity(p.opacity),
        fontWeight:FontWeight.w300)),textDirection:TextDirection.ltr)..layout();
      canvas.save();canvas.translate(p.x,p.y);canvas.rotate(p.angle);
      tp.paint(canvas,Offset(-tp.width/2,-tp.height/2));canvas.restore();
    }
  }
  @override bool shouldRepaint(StartBgPainter old) => true;
}

class UploadBgPainter extends CustomPainter {
  final double animValue;
  UploadBgPainter(this.animValue);
  static const List<String> _chars = [
    'अ','आ','इ','ई','उ','ऊ','ए','ओ','क','ख','ग','घ','च','छ','ज','झ',
    'ट','ठ','ड','ढ','त','थ','द','ध','न','प','फ','ब','भ','म','य','र',
    'ल','व','श','ष','स','ह','ॐ','।','क्ष','त्र','ज्ञ',
  ];
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Rect.fromLTWH(0,0,size.width,size.height), Paint()
      ..shader=const LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,
        colors:[Color(0xFF1A0A2E),Color(0xFF16213E)])
          .createShader(Rect.fromLTWH(0,0,size.width,size.height)));
    const cols=10;const rows=18;
    final cellW=size.width/cols;final cellH=size.height/rows;
    for (int row=0;row<rows;row++) for (int col=0;col<cols;col++) {
      final idx=(row*cols+col)%_chars.length;
      final wave=sin(animValue*2*pi+(row+col)*0.4);
      final opacity=(0.05+wave*0.04).clamp(0.02,0.12);
      final tp=TextPainter(text:TextSpan(text:_chars[idx],
        style:TextStyle(fontSize:13,
          color:Colors.deepPurpleAccent.withOpacity(opacity))),
        textDirection:TextDirection.ltr)..layout();
      tp.paint(canvas,Offset(col*cellW+(cellW-tp.width)/2,row*cellH+(cellH-tp.height)/2));
    }
  }
  @override bool shouldRepaint(UploadBgPainter old) => true;
}

class ExtractionBgPainter extends CustomPainter {
  final double animValue;
  ExtractionBgPainter(this.animValue);
  static const List<String> _chars = [
    'श्लो','क:','सर्वे','भवन्तु','सुखिन:','सर्वे','सन्तु','निरामया:',
    'ॐ','तत्','सत्','अहम्','ब्रह्म','अस्मि','शिवो','हम्',
  ];
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Rect.fromLTWH(0,0,size.width,size.height), Paint()
      ..shader=const LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,
        colors:[Color(0xFF0A1628),Color(0xFF0D2137)])
          .createShader(Rect.fromLTWH(0,0,size.width,size.height)));
    final scanY=size.height*animValue;
    canvas.drawRect(Rect.fromLTWH(0,scanY-30,size.width,60), Paint()
      ..shader=LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,
        colors:[Colors.cyanAccent.withOpacity(0),Colors.cyanAccent.withOpacity(0.25),
          Colors.cyanAccent.withOpacity(0)])
            .createShader(Rect.fromLTWH(0,scanY-30,size.width,60)));
    const rowCount=12;final rowH=size.height/rowCount;
    for (int i=0;i<rowCount;i++) {
      final rowY=i*rowH+rowH/2;
      final brightness=(1-((rowY-scanY).abs()/(size.height*0.3))).clamp(0.0,1.0);
      for (int j=0;j<4;j++) {
        final tp=TextPainter(text:TextSpan(text:_chars[(i*4+j)%_chars.length],
          style:TextStyle(fontSize:11,letterSpacing:1,
            color:Colors.cyanAccent.withOpacity(0.06+brightness*0.18))),
          textDirection:TextDirection.ltr)..layout();
        tp.paint(canvas,Offset(j*size.width/4+16,rowY-tp.height/2));
      }
    }
  }
  @override bool shouldRepaint(ExtractionBgPainter old) => true;
}

class AudioBgPainter extends CustomPainter {
  final double animValue;
  AudioBgPainter(this.animValue);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Rect.fromLTWH(0,0,size.width,size.height), Paint()
      ..shader=RadialGradient(center:Alignment.center,
        colors:const[Color(0xFF1B0033),Color(0xFF0A0014)])
          .createShader(Rect.fromLTWH(0,0,size.width,size.height)));
    final cx=size.width/2;final cy=size.height/2;
    for (int i=0;i<7;i++) {
      final phase=(animValue+i/7)%1.0;
      canvas.drawCircle(Offset(cx,cy),phase*size.width*0.75,
        Paint()..color=Colors.purpleAccent.withOpacity((1-phase)*0.15)
          ..style=PaintingStyle.stroke..strokeWidth=1.5);
    }
    final op=TextPainter(text:TextSpan(text:'ॐ',style:TextStyle(fontSize:80,
      color:Colors.white.withOpacity(0.07),fontWeight:FontWeight.bold)),
      textDirection:TextDirection.ltr)..layout();
    op.paint(canvas,Offset(cx-op.width/2,cy-op.height/2));
    final cc=['नम:','शिव','हरि','ॐ'];
    for (int i=0;i<4;i++) {
      final tp=TextPainter(text:TextSpan(text:cc[i],style:TextStyle(fontSize:14,
        color:Colors.purpleAccent.withOpacity(0.2))),textDirection:TextDirection.ltr)..layout();
      tp.paint(canvas,Offset(i<2?20.0:size.width-60,i.isEven?20.0:size.height-50));
    }
  }
  @override bool shouldRepaint(AudioBgPainter old) => true;
}

class TranslationBgPainter extends CustomPainter {
  final double animValue;
  TranslationBgPainter(this.animValue);
  static const _left=['अ','आ','इ','ई','उ','ऊ','ए','ओ','क','ख','ग','घ','च','छ','ज','झ','ट','ण','त','थ'];
  static const _right=['A','B','C','D','E','F','G','H','I','J','K','L','M','N','O','P','Q','R','S','T'];
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Rect.fromLTWH(0,0,size.width,size.height), Paint()
      ..shader=const LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,
        colors:[Color(0xFF0C1445),Color(0xFF1A0533)])
          .createShader(Rect.fromLTWH(0,0,size.width,size.height)));
    canvas.drawRect(Rect.fromLTWH(size.width/2-30,0,60,size.height), Paint()
      ..shader=LinearGradient(begin:Alignment.centerLeft,end:Alignment.centerRight,
        colors:[Colors.transparent,Colors.amber.withOpacity(0.08),Colors.transparent])
          .createShader(Rect.fromLTWH(0,0,size.width,size.height)));
    final offset=animValue*300;
    for (int i=0;i<20;i++) {
      void draw(String ch,double x,double y,Color col) {
        final tp=TextPainter(text:TextSpan(text:ch,
          style:TextStyle(fontSize:16,color:col.withOpacity(0.15))),
          textDirection:TextDirection.ltr)..layout();
        tp.paint(canvas,Offset(x,y));
      }
      draw(_left[i%_left.length],size.width*0.18,(i*35-offset)%size.height,Colors.deepPurpleAccent);
      draw(_right[i%_right.length],size.width*0.78,(i*35-(size.height-offset))%size.height,Colors.blueAccent);
    }
    for (int i=0;i<6;i++) {
      final pulse=sin(animValue*2*pi+i)*0.5+0.5;
      canvas.drawLine(Offset(size.width*0.25,size.height*(i+1)/7),
        Offset(size.width*0.75,size.height*(i+1)/7),
        Paint()..color=Colors.amber.withOpacity(0.04+pulse*0.06)..strokeWidth=0.5);
    }
  }
  @override bool shouldRepaint(TranslationBgPainter old) => true;
}

class CorrectionBgPainter extends CustomPainter {
  final double animValue;
  CorrectionBgPainter(this.animValue);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Rect.fromLTWH(0,0,size.width,size.height), Paint()
      ..shader=const LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,
        colors:[Color(0xFF0A2010),Color(0xFF0D3020)])
          .createShader(Rect.fromLTWH(0,0,size.width,size.height)));
    final chars=['।','॥','ं','ः','ँ','ृ','्','ॐ'];
    for (int i=0;i<12;i++) {
      final x=(i*73.0)%size.width;
      final y=(i*61.0+animValue*100)%size.height;
      final tp=TextPainter(text:TextSpan(text:chars[i%chars.length],
        style:TextStyle(fontSize:20,color:Colors.greenAccent.withOpacity(0.08))),
        textDirection:TextDirection.ltr)..layout();
      tp.paint(canvas,Offset(x,y));
    }
  }
  @override bool shouldRepaint(CorrectionBgPainter old) => true;
}

class PracticeBgPainter extends CustomPainter {
  final double animValue;
  PracticeBgPainter(this.animValue);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Rect.fromLTWH(0,0,size.width,size.height), Paint()
      ..shader=const LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,
        colors:[Color(0xFF1A1020),Color(0xFF0D0830)])
          .createShader(Rect.fromLTWH(0,0,size.width,size.height)));
    final cx=size.width/2;final cy=size.height/2;
    for (int i=0;i<20;i++) {
      final barH=(sin(animValue*2*pi+i*0.5)*0.5+0.5)*80+20;
      final x=cx-200+i*20.0;
      canvas.drawRect(
        Rect.fromLTWH(x,cy-barH/2,14,barH),
        Paint()..color=Colors.purpleAccent.withOpacity(0.08)..style=PaintingStyle.fill);
    }
  }
  @override bool shouldRepaint(PracticeBgPainter old) => true;
}

/// ================= ANIMATED BG =================

class AnimatedSanskritBg extends StatefulWidget {
  final Widget child;
  final String type;
  const AnimatedSanskritBg({required this.child,required this.type,super.key});
  @override State<AnimatedSanskritBg> createState()=>_AnimatedSanskritBgState();
}

class _AnimatedSanskritBgState extends State<AnimatedSanskritBg>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  List<SanskritParticle> _particles=[];
  static const _letters=['ॐ','अ','आ','इ','ई','उ','ऊ','ए','ओ','क','ख','ग','घ','ङ',
    'च','छ','ज','झ','ञ','ट','ठ','ड','ढ','ण','त','थ','द','ध','न','प','फ','ब','भ',
    'म','य','र','ल','व','श','ष','स','ह','ळ','क्ष','त्र','ज्ञ','।','॥','श्री','नम:','हरि'];
  @override
  void initState() {
    super.initState();
    _ctrl=AnimationController(vsync:this,duration:const Duration(seconds:8))..repeat();
    if (widget.type=='start') _initParticles();
    _ctrl.addListener(()=>setState((){}));
  }
  void _initParticles() {
    final rng=Random();
    _particles=List.generate(45,(_)=>SanskritParticle(
      x:rng.nextDouble()*400,y:rng.nextDouble()*800,
      size:14+rng.nextDouble()*28,speed:0.3+rng.nextDouble()*0.7,
      opacity:0.08+rng.nextDouble()*0.25,
      letter:_letters[rng.nextInt(_letters.length)],
      color:[Colors.amber,Colors.deepPurpleAccent,Colors.cyanAccent,
        Colors.white,Colors.pinkAccent][rng.nextInt(5)],
      angle:(rng.nextDouble()-0.5)*0.6,drift:(rng.nextDouble()-0.5)*0.8));
  }
  void _updateParticles(Size size) {
    for (final p in _particles) {
      p.y-=p.speed*1.2;p.x+=p.drift*0.3;p.angle+=0.002;
      if (p.y<-40){p.y=size.height+20;p.x=Random().nextDouble()*size.width;}
      if (p.x<-40) p.x=size.width+20;
      if (p.x>size.width+40) p.x=-20;
    }
  }
  @override void dispose(){_ctrl.dispose();super.dispose();}
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder:(ctx,constraints){
      final size=Size(constraints.maxWidth,constraints.maxHeight);
      if (widget.type=='start') _updateParticles(size);
      CustomPainter p;
      switch(widget.type){
        case 'upload':      p=UploadBgPainter(_ctrl.value);break;
        case 'extraction':  p=ExtractionBgPainter(_ctrl.value);break;
        case 'correction':  p=CorrectionBgPainter(_ctrl.value);break;
        case 'audio':       p=AudioBgPainter(_ctrl.value);break;
        case 'practice':    p=PracticeBgPainter(_ctrl.value);break;
        case 'translation': p=TranslationBgPainter(_ctrl.value);break;
        default:            p=StartBgPainter(_particles);
      }
      return Stack(fit:StackFit.expand,children:[
        CustomPaint(painter:p,size:size),widget.child]);
    });
  }
}

/// ================= APP =================

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override Widget build(BuildContext context)=>const MaterialApp(
    debugShowCheckedModeBanner:false,home:StartScreen());
}

/// ================= START =================

class StartScreen extends StatelessWidget {
  const StartScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(body:AnimatedSanskritBg(type:'start',child:SafeArea(child:Column(children:[
      const Spacer(flex:2),
      const Text('ॐ',style:TextStyle(fontSize:56,color:Colors.amber,
        shadows:[Shadow(color:Colors.amber,blurRadius:20)])),
      const SizedBox(height:12),
      const Text('Sanskrit Reader',style:TextStyle(fontSize:30,color:Colors.white,
        fontWeight:FontWeight.w300,letterSpacing:3)),
      const SizedBox(height:8),
      Text('संस्कृत पाठक',style:TextStyle(fontSize:18,
        color:Colors.white.withOpacity(0.5),letterSpacing:2)),
      const Spacer(flex:2),
      Padding(padding:const EdgeInsets.symmetric(horizontal:32),
        child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,
          children:['अ','आ','इ','ई'].map((c)=>Text(c,style:TextStyle(fontSize:22,
            color:Colors.amber.withOpacity(0.4),fontWeight:FontWeight.bold))).toList())),
      const SizedBox(height:20),
      GestureDetector(
        onTap:()=>Navigator.push(context,MaterialPageRoute(
          builder:(_)=>const UploadScreen())),
        child:Container(width:160,height:56,
          decoration:BoxDecoration(borderRadius:BorderRadius.circular(30),
            border:Border.all(color:Colors.amber.withOpacity(0.6),width:1.5),
            gradient:LinearGradient(colors:[Colors.amber.withOpacity(0.15),
              Colors.deepPurple.withOpacity(0.2)])),
          child:const Center(child:Text('Begin  →',style:TextStyle(
            color:Colors.amber,fontSize:18,letterSpacing:1.5))))),
      const SizedBox(height:20),
      Padding(padding:const EdgeInsets.symmetric(horizontal:32),
        child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,
          children:['उ','ऊ','ए','ओ'].map((c)=>Text(c,style:TextStyle(fontSize:22,
            color:Colors.deepPurpleAccent.withOpacity(0.4),
            fontWeight:FontWeight.bold))).toList())),
      const Spacer(),
    ]))));
  }
}

/// ================= UPLOAD =================

class UploadScreen extends StatefulWidget {
  const UploadScreen({super.key});
  @override State<UploadScreen> createState()=>_UploadScreenState();
}

class _UploadScreenState extends State<UploadScreen> {
  final ImagePicker _picker=ImagePicker();
  File? _image;Uint8List? _webImage;

  Future<void> pickImage(ImageSource source) async {
    final picked=await _picker.pickImage(source:source);
    if (picked!=null) {
      if (kIsWeb){final b=await picked.readAsBytes();setState(()=>_webImage=b);}
      else setState(()=>_image=File(picked.path));
    }
  }

  @override
  Widget build(BuildContext context) {
    bool selected=kIsWeb?_webImage!=null:_image!=null;
    return Scaffold(body:AnimatedSanskritBg(type:'upload',child:SafeArea(child:Column(children:[
      Padding(padding:const EdgeInsets.fromLTRB(8,8,16,0),child:Row(children:[
        IconButton(icon:const Icon(Icons.arrow_back,color:Colors.white70),
          onPressed:()=>Navigator.pop(context)),
        const Text('Select Image',style:TextStyle(color:Colors.white,fontSize:18)),
      ])),
      const Spacer(),
      Container(margin:const EdgeInsets.symmetric(horizontal:24),height:280,
        decoration:BoxDecoration(borderRadius:BorderRadius.circular(16),
          border:Border.all(color:Colors.deepPurpleAccent.withOpacity(0.5),width:1.5),
          color:Colors.white.withOpacity(0.05)),
        child:ClipRRect(borderRadius:BorderRadius.circular(15),
          child:kIsWeb
            ?(_webImage!=null
              ?Image.memory(_webImage!,fit:BoxFit.contain,width:double.infinity)
              :_ph())
            :(_image!=null
              ?Image.file(_image!,fit:BoxFit.contain,width:double.infinity)
              :_ph()))),
      const SizedBox(height:28),
      Row(mainAxisAlignment:MainAxisAlignment.spaceEvenly,children:[
        _glassButton(icon:Icons.camera_alt,label:'Camera',
          onTap:()=>pickImage(ImageSource.camera)),
        _glassButton(icon:Icons.photo_library,label:'Gallery',
          onTap:()=>pickImage(ImageSource.gallery)),
      ]),
      const Spacer(),
      Padding(padding:const EdgeInsets.fromLTRB(24,0,24,32),
        child:_glassButton(icon:Icons.arrow_forward,label:'Next',
          wide:true,enabled:selected,
          onTap:selected?()=>Navigator.push(context,MaterialPageRoute(
            builder:(_)=>ExtractionScreen(image:_image,webImage:_webImage))):null)),
    ]))));
  }
  Widget _ph()=>Center(child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[
    const Text('॰ ॰ ॰',style:TextStyle(fontSize:28,color:Colors.white24)),
    const SizedBox(height:8),
    Text('No image selected',style:TextStyle(color:Colors.white.withOpacity(0.3)))]));
}

/// ================= EXTRACTION =================

class ExtractionScreen extends StatefulWidget {
  final File? image;final Uint8List? webImage;
  const ExtractionScreen({super.key,this.image,this.webImage});
  @override State<ExtractionScreen> createState()=>_ExtractionScreenState();
}

class _ExtractionScreenState extends State<ExtractionScreen> {
  bool isLoading=false;

  Future<void> doExtraction() async {
    setState(()=>isLoading=true);
    try {
      String text='';
      if (kIsWeb&&widget.webImage!=null) text=await extractTextWeb(widget.webImage!);
      else if (widget.image!=null) text=await extractText(widget.image!);
      setState((){extractedText=text;isLoading=false;});
    } catch(e){setState((){extractedText='Error: $e';isLoading=false;});}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(body:AnimatedSanskritBg(type:'extraction',child:SafeArea(child:Column(children:[
      Padding(padding:const EdgeInsets.fromLTRB(8,8,16,0),child:Row(children:[
        IconButton(icon:const Icon(Icons.arrow_back,color:Colors.white70),
          onPressed:()=>Navigator.pop(context)),
        const Text('Extract Text',style:TextStyle(color:Colors.white,fontSize:18)),
      ])),
      // Image preview — fixed height, no Spacer used here
      if (kIsWeb?widget.webImage!=null:widget.image!=null)
        Container(margin:const EdgeInsets.fromLTRB(24,8,24,0),height:180,
          decoration:BoxDecoration(borderRadius:BorderRadius.circular(12),
            border:Border.all(color:Colors.cyanAccent.withOpacity(0.3))),
          child:ClipRRect(borderRadius:BorderRadius.circular(12),
            child:kIsWeb
              ?Image.memory(widget.webImage!,fit:BoxFit.contain,width:double.infinity)
              :Image.file(widget.image!,fit:BoxFit.contain,width:double.infinity))),
      const SizedBox(height:10),
      isLoading
        ?const Padding(padding:EdgeInsets.all(16),child:Column(children:[
            CircularProgressIndicator(color:Colors.cyanAccent),SizedBox(height:10),
            Text('Scanning manuscript...',
              style:TextStyle(color:Colors.cyanAccent,fontSize:13))]))
        :_glassButton(icon:Icons.document_scanner,label:'Extract Text',
            onTap:doExtraction),
      const SizedBox(height:12),
      // ── FIX: Expanded takes remaining space, no overflow ──
      Expanded(child:Container(
        margin:const EdgeInsets.fromLTRB(16,0,16,0),
        padding:const EdgeInsets.all(16),
        decoration:BoxDecoration(color:Colors.white.withOpacity(0.08),
          borderRadius:BorderRadius.circular(15),
          border:Border.all(color:Colors.cyanAccent.withOpacity(0.2))),
        child:SingleChildScrollView(child:extractedText.isEmpty
          ?Center(child:Padding(padding:const EdgeInsets.only(top:40),
              child:Text('Extracted text appears here',
                style:TextStyle(color:Colors.white.withOpacity(0.3)))))
          :Text(extractedText,style:const TextStyle(
              color:Colors.white,fontSize:16,height:1.7))))),
      // Next → Correction page
      Padding(padding:const EdgeInsets.fromLTRB(24,12,24,20),
        child:_glassButton(icon:Icons.spellcheck,label:'Review & Correct →',wide:true,
          enabled:extractedText.isNotEmpty&&!isLoading,
          onTap:extractedText.isNotEmpty?()=>Navigator.push(context,MaterialPageRoute(
            builder:(_)=>const CorrectionScreen())):null)),
    ]))));
  }
}

/// ================= CORRECTION PAGE =================

class CorrectionScreen extends StatefulWidget {
  const CorrectionScreen({super.key});
  @override State<CorrectionScreen> createState()=>_CorrectionScreenState();
}

class _CorrectionScreenState extends State<CorrectionScreen> {
  late TextEditingController _ctrl;
  bool _autoFixed=false;
  String _selectedCategory='all';

  @override
  void initState() {
    super.initState();
    final fixed=autoCorrectSanskrit(extractedText);
    extractedText=fixed;
    _ctrl=TextEditingController(text:fixed);
    _autoFixed=true;
  }

  @override void dispose(){_ctrl.dispose();super.dispose();}

  void _insert(String ch) {
    final pos=_ctrl.selection.baseOffset;
    final t=_ctrl.text;
    final newT=pos>=0?t.substring(0,pos)+ch+t.substring(pos):t+ch;
    _ctrl.text=newT;
    _ctrl.selection=TextSelection.collapsed(
      offset:(pos>=0?pos:t.length)+ch.length);
    extractedText=_ctrl.text;
  }

  List<Map<String,String>> get _filtered {
    switch(_selectedCategory) {
      case 'special': return _palette.where((p)=>
        ['Om','Danda','Double Danda','Chandrabindu','Anusvara',
         'Visarga','Avagraha','Halant'].contains(p['d'])).toList();
      case 'matra': return _palette.where((p)=>
        (p['d']??'').contains('matra')).toList();
      case 'ligature': return _palette.where((p)=>
        (p['l']?.length??0)>1&&!(p['d']??'').contains('matra')
        &&!['ॐ','।','॥','ँ','ं','ः','ऽ','्'].contains(p['l'])).toList();
      case 'consonant': return _palette.where((p)=>
        ['Ta','Tha','Da','Dha','Na-retroflex','sha','Sha','sa'].contains(p['d'])).toList();
      case 'number': return _palette.where((p)=>
        int.tryParse(p['d']??'')!=null).toList();
      default: return _palette;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(body:AnimatedSanskritBg(type:'correction',child:SafeArea(
      // ── FIX: wrap entire body in SingleChildScrollView is wrong for this layout.
      // Instead use Column with Expanded for the text field so nothing overflows.
      child:Column(children:[
        // AppBar row
        Padding(padding:const EdgeInsets.fromLTRB(8,8,16,0),child:Row(children:[
          IconButton(icon:const Icon(Icons.arrow_back,color:Colors.white70),
            onPressed:()=>Navigator.pop(context)),
          const Text('Review & Correct',style:TextStyle(color:Colors.white,fontSize:18)),
          const Spacer(),
          if (_autoFixed)
            Container(padding:const EdgeInsets.symmetric(horizontal:8,vertical:4),
              decoration:BoxDecoration(color:Colors.green.withOpacity(0.2),
                borderRadius:BorderRadius.circular(12),
                border:Border.all(color:Colors.greenAccent.withOpacity(0.4))),
              child:const Row(mainAxisSize:MainAxisSize.min,children:[
                Icon(Icons.check_circle,color:Colors.greenAccent,size:13),
                SizedBox(width:4),
                Text('Auto-fixed',style:TextStyle(color:Colors.greenAccent,fontSize:11)),
              ])),
        ])),

        // Info banner
        Padding(padding:const EdgeInsets.fromLTRB(16,6,16,0),
          child:Container(padding:const EdgeInsets.all(10),
            decoration:BoxDecoration(color:Colors.white.withOpacity(0.06),
              borderRadius:BorderRadius.circular(10),
              border:Border.all(color:Colors.greenAccent.withOpacity(0.2))),
            child:Row(children:[
              const Icon(Icons.edit_note,color:Colors.greenAccent,size:16),
              const SizedBox(width:8),
              Expanded(child:Text(
                'OCR auto-corrected. Edit text directly or tap characters below to insert.',
                style:TextStyle(color:Colors.white.withOpacity(0.6),fontSize:11))),
            ]))),

        const SizedBox(height:8),

        // Character palette — fixed height so it never pushes content out
        Container(margin:const EdgeInsets.fromLTRB(16,0,16,0),
          padding:const EdgeInsets.all(10),
          decoration:BoxDecoration(color:Colors.white.withOpacity(0.07),
            borderRadius:BorderRadius.circular(14),
            border:Border.all(color:Colors.greenAccent.withOpacity(0.25))),
          child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            // Category tabs
            SingleChildScrollView(scrollDirection:Axis.horizontal,
              child:Row(children:[
                for (final tab in [
                  {'k':'all','l':'All'},
                  {'k':'special','l':'Special'},
                  {'k':'matra','l':'Matrā'},
                  {'k':'ligature','l':'Ligatures'},
                  {'k':'consonant','l':'Consonants'},
                  {'k':'number','l':'Numbers'},
                ])
                  GestureDetector(
                    onTap:()=>setState(()=>_selectedCategory=tab['k']!),
                    child:Container(
                      margin:const EdgeInsets.only(right:6),
                      padding:const EdgeInsets.symmetric(horizontal:10,vertical:4),
                      decoration:BoxDecoration(
                        color:_selectedCategory==tab['k']
                          ?Colors.greenAccent.withOpacity(0.2):Colors.white.withOpacity(0.07),
                        borderRadius:BorderRadius.circular(12),
                        border:Border.all(color:_selectedCategory==tab['k']
                          ?Colors.greenAccent:Colors.white24)),
                      child:Text(tab['l']!,style:TextStyle(fontSize:11,
                        color:_selectedCategory==tab['k']?Colors.greenAccent:Colors.white54)))),
              ])),
            const SizedBox(height:8),
            // Char grid — constrained height with scrolling
            SizedBox(height:100,child:SingleChildScrollView(
              child:Wrap(spacing:6,runSpacing:6,
                children:_filtered.map((item)=>Tooltip(message:item['d']!,
                  child:GestureDetector(
                    onTap:()=>_insert(item['l']!),
                    child:Container(
                      constraints:const BoxConstraints(minWidth:42),
                      height:42,padding:const EdgeInsets.symmetric(horizontal:4),
                      decoration:BoxDecoration(
                        color:Colors.white.withOpacity(0.1),
                        borderRadius:BorderRadius.circular(8),
                        border:Border.all(color:Colors.white24)),
                      child:Center(child:Text(item['l']!,
                        style:const TextStyle(color:Colors.white,fontSize:17)))))
                )).toList()))),
            const SizedBox(height:8),
            // Re-run auto fix button
            GestureDetector(
              onTap:(){
                final f=autoCorrectSanskrit(_ctrl.text);
                setState((){_ctrl.text=f;extractedText=f;});
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                  content:Text('Auto-correction applied ✓'),
                  backgroundColor:Colors.green,duration:Duration(seconds:2)));
              },
              child:Container(padding:const EdgeInsets.symmetric(horizontal:12,vertical:6),
                decoration:BoxDecoration(color:Colors.green.withOpacity(0.15),
                  borderRadius:BorderRadius.circular(8),
                  border:Border.all(color:Colors.greenAccent.withOpacity(0.4))),
                child:const Row(mainAxisSize:MainAxisSize.min,children:[
                  Icon(Icons.auto_fix_high,color:Colors.greenAccent,size:14),
                  SizedBox(width:6),
                  Text('Re-run Auto-Fix',style:TextStyle(color:Colors.greenAccent,fontSize:12)),
                ]))),
          ])),

        const SizedBox(height:8),

        // ── FIX: Expanded text field — fills remaining space, no overflow ──
        Expanded(child:Container(
          margin:const EdgeInsets.fromLTRB(16,0,16,0),
          decoration:BoxDecoration(color:Colors.white.withOpacity(0.08),
            borderRadius:BorderRadius.circular(15),
            border:Border.all(color:Colors.greenAccent.withOpacity(0.2))),
          child:TextField(
            controller:_ctrl,maxLines:null,expands:true,
            style:const TextStyle(color:Colors.white,fontSize:17,height:1.8),
            decoration:InputDecoration(
              contentPadding:const EdgeInsets.all(16),border:InputBorder.none,
              hintText:'Edit corrected text here...',
              hintStyle:TextStyle(color:Colors.white.withOpacity(0.3))),
            onChanged:(v){extractedText=v;}))),

        // Next → Audio
        Padding(padding:const EdgeInsets.fromLTRB(24,12,24,20),
          child:_glassButton(icon:Icons.volume_up,label:'Proceed to Audio →',wide:true,
            onTap:(){
              extractedText=_ctrl.text;
              Navigator.push(context,MaterialPageRoute(
                builder:(_)=>const AudioScreen()));
            })),
      ]))));
  }
}

/// ================= AUDIO =================

class AudioScreen extends StatefulWidget {
  const AudioScreen({super.key});
  @override State<AudioScreen> createState()=>_AudioScreenState();
}

class _AudioScreenState extends State<AudioScreen> {
  FlutterTts tts=FlutterTts();
  bool isSpeaking=false,isPaused=false;
  List<String> words=[];
  int highlightedIndex=-1;
  Timer? _wordTimer;
  int _timerWordIndex=0;
  final ScrollController _scrollController=ScrollController();
  final List<GlobalKey> _wordKeys=[];

  @override
  void initState() {
    super.initState();
    words=extractedText.split(RegExp(r'\s+')).where((w)=>w.isNotEmpty).toList();
    _wordKeys.addAll(List.generate(words.length,(_)=>GlobalKey()));
    _setupTts();
  }

  void _setupTts() {
    tts.setProgressHandler((text,start,end,word){
      _wordTimer?.cancel();
      int idx=words.indexWhere((w)=>w==word);
      if (idx!=-1&&idx<=highlightedIndex){
        final ni=words.indexWhere((w)=>w==word,highlightedIndex+1);
        if (ni!=-1) idx=ni;
      }
      if (mounted){setState(()=>highlightedIndex=idx);_scrollToWord(idx);}
    });
    tts.setCompletionHandler((){
      _wordTimer?.cancel();
      if (mounted) setState((){isSpeaking=false;isPaused=false;
        highlightedIndex=-1;_timerWordIndex=0;});
    });
    tts.setCancelHandler((){
      _wordTimer?.cancel();
      if (mounted) setState((){isSpeaking=false;isPaused=false;
        highlightedIndex=-1;_timerWordIndex=0;});
    });
    tts.setErrorHandler((_){
      _wordTimer?.cancel();
      if (mounted) setState((){isSpeaking=false;isPaused=false;
        highlightedIndex=-1;_timerWordIndex=0;});
    });
  }

  void _scrollToWord(int index) {
    if (index<0||index>=_wordKeys.length) return;
    final ctx=_wordKeys[index].currentContext;
    if (ctx!=null) Scrollable.ensureVisible(ctx,
      duration:const Duration(milliseconds:200),alignment:0.4);
  }

  void _startWordTimer() {
    _timerWordIndex=0;
    _wordTimer=Timer.periodic(const Duration(milliseconds:860),(t){
      if (!mounted||_timerWordIndex>=words.length){t.cancel();return;}
      setState(()=>highlightedIndex=_timerWordIndex);
      _scrollToWord(_timerWordIndex);
      _timerWordIndex++;
    });
  }

  /// ── FIX: Use Sanskrit ('sa') matching valmikiramayan.net style.
  /// Falls back through hi-IN → en-US if 'sa' is unavailable on device.
  Future<void> _play() async {
    try {
      final langs = await tts.getLanguages as List;
      // Prefer Sanskrit, then Hindi, then English as final fallback
      String chosenLang = 'san';
      if (langs.any((l) => l.toString().startsWith('sa'))) {
        chosenLang = langs.firstWhere((l) => l.toString().startsWith('sa')).toString();
      } else if (langs.any((l) => l.toString().startsWith('hi'))) {
        chosenLang = langs.firstWhere((l) => l.toString().startsWith('hi')).toString();
      }
      await tts.setLanguage(chosenLang);
    } catch (_) {
      // If getLanguages fails, try setting Sanskrit directly
      try { await tts.setLanguage('sa'); } catch (_) {
        await tts.setLanguage('hi-IN');
      }
    }
    // Slow deliberate pace matching valmikiramayan.net recitation style
    await tts.setSpeechRate(0.8);
    await tts.setPitch(1.0);
    await tts.setVolume(1.0);
    setState((){isSpeaking=true;isPaused=false;highlightedIndex=-1;_timerWordIndex=0;});
    _startWordTimer();
    await tts.speak(extractedText);
  }

  Future<void> _pause() async {
    _wordTimer?.cancel();
    final r=await tts.pause();
    if (r==1&&mounted) setState(()=>isPaused=true);
  }

  Future<void> _resume() async {
    _timerWordIndex=highlightedIndex.clamp(0,words.length-1);
    setState(()=>isPaused=false);
    _startWordTimer();
    await tts.speak(extractedText);
  }

  Future<void> _stop() async {
    _wordTimer?.cancel();await tts.stop();
    if (mounted) setState((){isSpeaking=false;isPaused=false;
      highlightedIndex=-1;_timerWordIndex=0;});
  }

  @override
  void dispose(){_wordTimer?.cancel();_scrollController.dispose();tts.stop();super.dispose();}

  @override
  Widget build(BuildContext context) {
    return Scaffold(body:AnimatedSanskritBg(type:'audio',child:SafeArea(child:Column(children:[
      Padding(padding:const EdgeInsets.fromLTRB(8,8,16,0),child:Row(children:[
        IconButton(icon:const Icon(Icons.arrow_back,color:Colors.white70),
          onPressed:(){_stop();Navigator.pop(context);}),
        const Text('Listen & Follow',style:TextStyle(color:Colors.white,fontSize:18)),
        const Spacer(),
        if (isSpeaking) Container(
          padding:const EdgeInsets.symmetric(horizontal:10,vertical:4),
          decoration:BoxDecoration(color:Colors.white12,
            borderRadius:BorderRadius.circular(20)),
          child:Text('${highlightedIndex+1} / ${words.length}',
            style:const TextStyle(color:Colors.white70,fontSize:12))),
      ])),

      // ── FIX: Expanded takes all middle space — no overflow ──
      Expanded(child:Container(
        margin:const EdgeInsets.fromLTRB(16,10,16,0),
        padding:const EdgeInsets.all(16),
        decoration:BoxDecoration(color:Colors.white.withOpacity(0.93),
          borderRadius:BorderRadius.circular(15),
          boxShadow:[BoxShadow(color:Colors.black.withOpacity(0.15),
            blurRadius:10,offset:const Offset(0,4))]),
        child:SingleChildScrollView(controller:_scrollController,
          child:words.isEmpty
            ?const Center(child:Text('No text to read',
                style:TextStyle(color:Colors.grey)))
            :Wrap(spacing:6,runSpacing:10,
              children:List.generate(words.length,(i){
                final isH=i==highlightedIndex;final isPast=i<highlightedIndex;
                return AnimatedContainer(
                  key:_wordKeys[i],
                  duration:const Duration(milliseconds:150),curve:Curves.easeOut,
                  padding:const EdgeInsets.symmetric(horizontal:6,vertical:3),
                  decoration:BoxDecoration(
                    color:isH?Colors.amber.shade400:isPast?Colors.green.shade100:Colors.transparent,
                    borderRadius:BorderRadius.circular(6),
                    border:isH?Border.all(color:Colors.orange.shade600,width:1.5):null,
                    boxShadow:isH?[BoxShadow(color:Colors.amber.withOpacity(0.5),blurRadius:6)]:null),
                  child:Text(words[i],style:TextStyle(
                    fontSize:isH?18:16,
                    fontWeight:isH?FontWeight.bold:FontWeight.normal,
                    color:isH?Colors.black:isPast?Colors.green.shade700:Colors.black87)));
              }))))),

      // Pronunciation tip — compact, fixed height
      Padding(padding:const EdgeInsets.fromLTRB(16,6,16,0),
        child:Container(padding:const EdgeInsets.symmetric(horizontal:12,vertical:6),
          decoration:BoxDecoration(color:Colors.white.withOpacity(0.05),
            borderRadius:BorderRadius.circular(10),
            border:Border.all(color:Colors.purpleAccent.withOpacity(0.2))),
          child:Row(children:[
            const Icon(Icons.music_note,color:Color.fromARGB(255, 0, 0, 0),size:14),
            const SizedBox(width:6),
            Expanded(child:Text(
              'Sanskrit TTS (sa) · rate 0.35 · classical recitation pace',
              style:TextStyle(color:Colors.white.withOpacity(0.45),fontSize:10))),
          ]))),

      const SizedBox(height:8),

      // Controls — no Spacer, fixed layout
      Row(mainAxisAlignment:MainAxisAlignment.center,children:[
        IconButton(tooltip:'Stop',
          icon:Icon(Icons.stop_circle_outlined,size:52,
            color:(isSpeaking||isPaused)?Colors.white70:Colors.white30),
          onPressed:(isSpeaking||isPaused)?_stop:null),
        const SizedBox(width:16),
        Container(
          decoration:BoxDecoration(shape:BoxShape.circle,
            boxShadow:[BoxShadow(color:Colors.white.withOpacity(0.3),blurRadius:16)]),
          child:IconButton(
            tooltip:isSpeaking&&!isPaused?'Pause':'Play',
            icon:Icon(isSpeaking&&!isPaused?Icons.pause_circle:Icons.play_circle,
              size:72,color:Colors.white),
            onPressed:(){
              if (!isSpeaking) _play();
              else if (isPaused) _resume();
              else _pause();
            })),
      ]),

      const SizedBox(height:8),

      // Bottom nav row
      Padding(padding:const EdgeInsets.fromLTRB(20,0,20,20),
        child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
          _glassButton(icon:Icons.arrow_back,label:'Prev',
            onTap:(){_stop();Navigator.pop(context);}),
          _glassButton(icon:Icons.mic,label:'Practice Voice →',
            onTap:(){_stop();Navigator.push(context,MaterialPageRoute(
              builder:(_)=>const VoicePracticeScreen()));}),
        ])),
    ]))));
  }
}

/// ================= VOICE PRACTICE PAGE =================

class VoicePracticeScreen extends StatefulWidget {
  const VoicePracticeScreen({super.key});
  @override State<VoicePracticeScreen> createState()=>_VoicePracticeScreenState();
}

class _VoicePracticeScreenState extends State<VoicePracticeScreen> {
  final stt.SpeechToText _speech=stt.SpeechToText();
  bool _speechAvailable=false,_isRecording=false;
  String _spokenText='';
  double _accuracy=-1;
  List<_WordResult> _diff=[];

  @override
  void initState() {
    super.initState();
    _initSpeech();
  }

  Future<void> _initSpeech() async {
    _speechAvailable=await _speech.initialize(
      onError:(e){debugPrint('STT error: $e');setState(()=>_isRecording=false);},
      onStatus:(s)=>debugPrint('STT: $s'));
    setState((){});
  }

  Future<void> _startRecording() async {
    if (!_speechAvailable) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content:Text('Microphone not available. Check permissions.'),
        backgroundColor:Colors.red));
      return;
    }
    setState((){_spokenText='';_accuracy=-1;_diff=[];_isRecording=true;});

    final locales=await _speech.locales();
    String bestLocale='hi_IN';
    for (final loc in locales) {
      if (loc.localeId.startsWith('hi_')){bestLocale=loc.localeId;break;}
    }

    await _speech.listen(
      onResult:(result){
        setState((){
          _spokenText=result.recognizedWords;
          if (result.finalResult) _computeResult(result.recognizedWords);
        });
      },
      localeId:bestLocale,
      listenFor:const Duration(seconds:120),
      pauseFor:const Duration(seconds:6),
      partialResults:true,
      cancelOnError:false,
    );
  }

  Future<void> _stopRecording() async {
    await _speech.stop();
    setState((){
      _isRecording=false;
      if (_spokenText.isNotEmpty) _computeResult(_spokenText);
    });
  }

  void _computeResult(String spoken) {
    _accuracy=computeAccuracy(extractedText,spoken);
    final orig=extractedText.trim().split(RegExp(r'\s+'))
      .where((w)=>w.isNotEmpty).toList();
    final spok=spoken.trim().split(RegExp(r'\s+'))
      .where((w)=>w.isNotEmpty).toList();
    final copy=List<String>.from(spok);
    _diff=orig.map((w){
      final idx=copy.indexOf(w);
      if (idx!=-1){copy.removeAt(idx);return _WordResult(w,true);}
      return _WordResult(w,false);
    }).toList();
  }

  Color _accColor(double a)=>a>=80?Colors.greenAccent:a>=50?Colors.amber:Colors.redAccent;
  String _accLabel(double a){
    if (a>=90) return 'Perfect recitation! 🙏';
    if (a>=80) return 'Excellent! 🎉';
    if (a>=60) return 'Good work! 👍';
    if (a>=40) return 'Getting there 📖';
    return 'Keep practising 💪';
  }

  @override void dispose(){_speech.stop();super.dispose();}

  @override
  Widget build(BuildContext context) {
    return Scaffold(body:AnimatedSanskritBg(type:'practice',child:SafeArea(child:Column(children:[

      // AppBar
      Padding(padding:const EdgeInsets.fromLTRB(8,8,16,0),child:Row(children:[
        IconButton(icon:const Icon(Icons.arrow_back,color:Colors.white70),
          onPressed:(){_speech.stop();Navigator.pop(context);}),
        const Text('Voice Practice',style:TextStyle(color:Colors.white,fontSize:18)),
        const Spacer(),
        if (_isRecording) const _PulsingDot(),
      ])),

      // Reference text — compact fixed-height box
      Padding(padding:const EdgeInsets.fromLTRB(16,8,16,0),child:Column(
        crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text('Recite this text:',style:TextStyle(color:Colors.white.withOpacity(0.5),fontSize:12)),
          const SizedBox(height:6),
          Container(width:double.infinity,
            constraints:const BoxConstraints(maxHeight:90),
            padding:const EdgeInsets.all(12),
            decoration:BoxDecoration(color:Colors.white.withOpacity(0.07),
              borderRadius:BorderRadius.circular(12),
              border:Border.all(color:Colors.purpleAccent.withOpacity(0.3))),
            child:SingleChildScrollView(child:Text(extractedText,
              style:const TextStyle(color:Colors.white,fontSize:14,height:1.6)))),
        ])),

      const SizedBox(height:12),

      // Record button
      Center(child:GestureDetector(
        onTap:_speechAvailable?(_isRecording?_stopRecording:_startRecording):null,
        child:AnimatedContainer(
          duration:const Duration(milliseconds:300),
          width:_isRecording?90:80,height:_isRecording?90:80,
          decoration:BoxDecoration(
            shape:BoxShape.circle,
            color:_isRecording?Colors.red.withOpacity(0.3):Colors.amber.withOpacity(0.2),
            border:Border.all(
              color:_isRecording?Colors.redAccent:Colors.amber,width:2),
            boxShadow:[BoxShadow(
              color:(_isRecording?Colors.red:Colors.amber).withOpacity(0.3),
              blurRadius:20)]),
          child:Icon(_isRecording?Icons.stop:Icons.mic,
            color:_isRecording?Colors.redAccent:Colors.amber,size:38)))),

      const SizedBox(height:6),
      Text(_isRecording?'Tap to stop':'Tap to record',
        style:TextStyle(color:Colors.white.withOpacity(0.5),fontSize:13)),

      if (_isRecording&&_spokenText.isNotEmpty)
        Padding(padding:const EdgeInsets.fromLTRB(16,8,16,0),
          child:Container(padding:const EdgeInsets.all(10),
            decoration:BoxDecoration(color:Colors.white.withOpacity(0.06),
              borderRadius:BorderRadius.circular(10)),
            child:Text('Hearing: $_spokenText',
              style:TextStyle(color:Colors.white.withOpacity(0.6),fontSize:12)))),

      const SizedBox(height:8),

      // ── FIX: Expanded scrollable results — no overflow ──
      Expanded(child:SingleChildScrollView(
        padding:const EdgeInsets.fromLTRB(16,0,16,0),
        child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[

          if (_spokenText.isNotEmpty&&!_isRecording)...[
            Text('You said:',style:TextStyle(color:Colors.white.withOpacity(0.5),fontSize:12)),
            const SizedBox(height:6),
            Container(width:double.infinity,padding:const EdgeInsets.all(12),
              decoration:BoxDecoration(color:Colors.white.withOpacity(0.07),
                borderRadius:BorderRadius.circular(10),
                border:Border.all(color:Colors.white12)),
              child:Text(_spokenText,
                style:const TextStyle(color:Colors.white,fontSize:14,height:1.5))),
            const SizedBox(height:14),
          ],

          if (_accuracy>=0)...[
            Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
              Text('Word Accuracy',style:TextStyle(
                color:Colors.white.withOpacity(0.6),fontSize:13)),
              Text('${_accuracy.toStringAsFixed(1)}%',style:TextStyle(
                color:_accColor(_accuracy),fontSize:26,fontWeight:FontWeight.bold)),
            ]),
            const SizedBox(height:8),
            ClipRRect(borderRadius:BorderRadius.circular(8),
              child:LinearProgressIndicator(
                value:_accuracy/100,minHeight:12,backgroundColor:Colors.white12,
                valueColor:AlwaysStoppedAnimation(_accColor(_accuracy)))),
            const SizedBox(height:8),
            Text(_accLabel(_accuracy),
              style:TextStyle(color:_accColor(_accuracy),fontSize:14,
                fontWeight:FontWeight.w500)),
            const SizedBox(height:16),
            Text('Word breakdown:',style:TextStyle(
              color:Colors.white.withOpacity(0.5),fontSize:12)),
            const SizedBox(height:8),
            Wrap(spacing:6,runSpacing:6,
              children:_diff.map((wr)=>Container(
                padding:const EdgeInsets.symmetric(horizontal:8,vertical:5),
                decoration:BoxDecoration(
                  color:wr.correct?Colors.green.withOpacity(0.2):Colors.red.withOpacity(0.15),
                  borderRadius:BorderRadius.circular(6),
                  border:Border.all(color:wr.correct
                    ?Colors.greenAccent.withOpacity(0.5):Colors.redAccent.withOpacity(0.4))),
                child:Text(wr.word,style:TextStyle(fontSize:14,
                  color:wr.correct?Colors.greenAccent:Colors.redAccent)))).toList()),
            const SizedBox(height:10),
            Row(children:[
              _legend(Colors.greenAccent,'Correct'),
              const SizedBox(width:16),
              _legend(Colors.redAccent,'Missed'),
            ]),
            const SizedBox(height:14),
            if (_accuracy<100)
              Container(padding:const EdgeInsets.all(10),
                decoration:BoxDecoration(color:Colors.white.withOpacity(0.05),
                  borderRadius:BorderRadius.circular(8),
                  border:Border.all(color:Colors.white12)),
                child:Text(
                  'Tip: Listen to the audio again, then try recording. '
                  'Focus on the red words — those are the ones to practise.',
                  style:TextStyle(color:Colors.white.withOpacity(0.45),fontSize:12))),
          ],

          if (_accuracy<0&&!_isRecording&&_spokenText.isEmpty)
            Center(child:Padding(padding:const EdgeInsets.only(top:30),
              child:Text('Press the mic button and recite the text above',
                style:TextStyle(color:Colors.white.withOpacity(0.3),fontSize:13),
                textAlign:TextAlign.center))),

          const SizedBox(height:10),
        ]))),

      // Bottom nav — always visible, fixed at bottom
      Padding(padding:const EdgeInsets.fromLTRB(20,8,20,20),
        child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
          _glassButton(icon:Icons.arrow_back,label:'Prev',
            onTap:(){_speech.stop();Navigator.pop(context);}),
          _glassButton(icon:Icons.translate,label:'Translate →',
            onTap:(){_speech.stop();Navigator.push(context,MaterialPageRoute(
              builder:(_)=>const TranslationScreen()));}),
        ])),
    ]))));
  }

  Widget _legend(Color color,String label)=>Row(mainAxisSize:MainAxisSize.min,children:[
    Container(width:12,height:12,decoration:BoxDecoration(
      color:color.withOpacity(0.3),borderRadius:BorderRadius.circular(3),
      border:Border.all(color:color.withOpacity(0.6)))),
    const SizedBox(width:4),
    Text(label,style:TextStyle(color:Colors.white.withOpacity(0.4),fontSize:11)),
  ]);
}

class _WordResult {
  final String word;final bool correct;
  const _WordResult(this.word,this.correct);
}

class _PulsingDot extends StatefulWidget {
  const _PulsingDot();
  @override State<_PulsingDot> createState()=>_PulsingDotState();
}
class _PulsingDotState extends State<_PulsingDot> with SingleTickerProviderStateMixin {
  late AnimationController _c;late Animation<double> _a;
  @override void initState(){super.initState();
    _c=AnimationController(vsync:this,duration:const Duration(milliseconds:700))..repeat(reverse:true);
    _a=Tween<double>(begin:0.3,end:1.0).animate(_c);}
  @override void dispose(){_c.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>AnimatedBuilder(animation:_a,
    builder:(_,__)=>Container(width:12,height:12,
      decoration:BoxDecoration(shape:BoxShape.circle,
        color:Colors.redAccent.withOpacity(_a.value))));
}

/// ================= TRANSLATION =================

class TranslationScreen extends StatefulWidget {
  const TranslationScreen({super.key});
  @override State<TranslationScreen> createState()=>_TranslationScreenState();
}

class _TranslationScreenState extends State<TranslationScreen> {
  String selectedLangCode='en',selectedLangName='English';
  bool isTranslating=false;String detectedSource='';

  final Map<String,String> _languages={
    "English":"en","Hindi":"hi","Tamil":"ta","Telugu":"te",
    "Kannada":"kn","Malayalam":"ml","Bengali":"bn","Marathi":"mr",
    "Gujarati":"gu","Punjabi":"pa","Urdu":"ur","Sanskrit":"sa",
    "French":"fr","German":"de","Spanish":"es","Italian":"it",
    "Portuguese":"pt","Russian":"ru","Arabic":"ar",
    "Chinese (Simp.)":"zh-CN","Chinese (Trad.)":"zh-TW",
    "Japanese":"ja","Korean":"ko","Dutch":"nl","Greek":"el",
    "Turkish":"tr","Vietnamese":"vi","Thai":"th",
    "Indonesian":"id","Swahili":"sw",
  };

  Future<void> doTranslate() async {
    if (extractedText.trim().isEmpty) return;
    setState(()=>isTranslating=true);
    try {
      final r=await http.post(Uri.parse('$baseUrl/translate'),
        headers:{'Content-Type':'application/json'},
        body:jsonEncode({'text':extractedText,'dest':selectedLangCode}));
      final d=jsonDecode(r.body);
      if (r.statusCode==200){
        setState((){translatedText=d['translated'];
          detectedSource=d['src']??'';isTranslating=false;});
      } else {
        setState((){translatedText='Error: ${d['error']}';isTranslating=false;});
      }
    } catch(e){setState((){translatedText='Error: $e';isTranslating=false;});}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(body:AnimatedSanskritBg(type:'translation',child:SafeArea(
      child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Padding(padding:const EdgeInsets.fromLTRB(8,8,16,0),child:Row(children:[
          IconButton(icon:const Icon(Icons.arrow_back,color:Colors.white70),
            onPressed:()=>Navigator.pop(context)),
          const Text('Translation',style:TextStyle(color:Colors.white,fontSize:18)),
        ])),
        Padding(padding:const EdgeInsets.fromLTRB(16,8,16,0),
          child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text('Original Text',style:TextStyle(color:Colors.white.withOpacity(0.5),fontSize:12)),
            const SizedBox(height:5),
            Container(width:double.infinity,constraints:const BoxConstraints(maxHeight:80),
              padding:const EdgeInsets.all(12),
              decoration:BoxDecoration(color:Colors.white.withOpacity(0.07),
                borderRadius:BorderRadius.circular(12),border:Border.all(color:Colors.white12)),
              child:SingleChildScrollView(child:Text(
                extractedText.isEmpty?'No text extracted':extractedText,
                style:const TextStyle(color:Colors.white,fontSize:13)))),
            if (detectedSource.isNotEmpty)
              Padding(padding:const EdgeInsets.only(top:4),
                child:Text('Detected: $detectedSource',
                  style:TextStyle(color:Colors.white.withOpacity(0.4),fontSize:11))),
          ])),
        const SizedBox(height:10),
        Padding(padding:const EdgeInsets.symmetric(horizontal:16),
          child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text('Translate to',style:TextStyle(color:Colors.white.withOpacity(0.5),fontSize:12)),
            const SizedBox(height:5),
            Container(padding:const EdgeInsets.symmetric(horizontal:16),
              decoration:BoxDecoration(color:Colors.white.withOpacity(0.07),
                borderRadius:BorderRadius.circular(12),border:Border.all(color:Colors.white12)),
              child:DropdownButtonHideUnderline(child:DropdownButton<String>(
                value:selectedLangCode,dropdownColor:const Color(0xFF1A0533),
                isExpanded:true,iconEnabledColor:Colors.white54,
                style:const TextStyle(color:Colors.white,fontSize:15),
                items:_languages.entries.map((e)=>
                  DropdownMenuItem(value:e.value,child:Text(e.key))).toList(),
                onChanged:(v){setState((){selectedLangCode=v!;
                  selectedLangName=_languages.keys.firstWhere((k)=>_languages[k]==v);});},
              ))),
          ])),
        const SizedBox(height:10),
        Padding(padding:const EdgeInsets.symmetric(horizontal:16),
          child:_glassButton(icon:Icons.translate,
            label:isTranslating?'Translating...':'Translate to $selectedLangName',
            wide:true,enabled:!isTranslating,
            onTap:isTranslating?null:doTranslate,loading:isTranslating)),
        const SizedBox(height:10),
        Padding(padding:const EdgeInsets.symmetric(horizontal:16),
          child:Text('Translated Text',
            style:TextStyle(color:Colors.white.withOpacity(0.5),fontSize:12))),
        const SizedBox(height:5),
        // ── FIX: Expanded fills remaining space ──
        Expanded(child:Container(
          margin:const EdgeInsets.symmetric(horizontal:16),
          padding:const EdgeInsets.all(16),
          decoration:BoxDecoration(color:Colors.white.withOpacity(0.08),
            borderRadius:BorderRadius.circular(15),
            border:Border.all(color:Colors.amber.withOpacity(0.2))),
          child:SingleChildScrollView(child:Text(
            translatedText.isEmpty?'Translation appears here...':translatedText,
            style:TextStyle(fontSize:16,height:1.6,
              color:translatedText.isEmpty?Colors.white24:Colors.white))))),
        Padding(padding:const EdgeInsets.fromLTRB(16,10,16,20),
          child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
            _glassButton(icon:Icons.arrow_back,label:'Prev',
              onTap:()=>Navigator.pop(context)),
            _glassButton(icon:Icons.restart_alt,label:'Restart',
              onTap:(){
                extractedText='';translatedText='';
                Navigator.pushAndRemoveUntil(context,
                  MaterialPageRoute(builder:(_)=>const UploadScreen()),(r)=>false);
              }),
          ])),
      ]))));
  }
}

/// ================= SHARED GLASS BUTTON =================

Widget _glassButton({
  required IconData icon,required String label,
  VoidCallback? onTap,bool wide=false,bool enabled=true,bool loading=false,
}){
  return GestureDetector(onTap:enabled?onTap:null,
    child:AnimatedOpacity(opacity:enabled?1.0:0.4,
      duration:const Duration(milliseconds:200),
      child:Container(
        width:wide?double.infinity:null,
        padding:const EdgeInsets.symmetric(horizontal:20,vertical:13),
        decoration:BoxDecoration(borderRadius:BorderRadius.circular(14),
          border:Border.all(color:Colors.white.withOpacity(0.2),width:1),
          gradient:LinearGradient(colors:[Colors.white.withOpacity(0.12),
            Colors.white.withOpacity(0.05)])),
        child:Row(mainAxisSize:wide?MainAxisSize.max:MainAxisSize.min,
          mainAxisAlignment:MainAxisAlignment.center,children:[
            if (loading) const SizedBox(width:16,height:16,
              child:CircularProgressIndicator(strokeWidth:2,color:Colors.white))
            else Icon(icon,color:Colors.white,size:18),
            const SizedBox(width:8),
            Text(label,style:const TextStyle(color:Colors.white,fontSize:15,letterSpacing:0.5)),
          ]))));
}