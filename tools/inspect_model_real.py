from ai_edge_litert.interpreter import Interpreter

MODEL = r'D:\Visikom\app\assets\models\visikom_mobilenetv2_float16.tflite'
interp = Interpreter(model_path=MODEL)
interp.allocate_tensors()

details = interp.get_tensor_details()

print('=== 1. TENSOR INPUT ===')
for inp in interp.get_input_details():
    print(f"Name: {inp['name']}, Shape: {inp['shape']}, Dtype: {inp['dtype']}")

print('\n=== 2. TAHAP RESCALING (Layer 1) ===')
for d in details:
    if 'rescaling' in d['name']:
        print(f"Index {d['index']}: {d['name']} -> Shape: {d['shape']}")

print('\n=== 3. TAHAP CONV1 (Konvolusi Pertama: Filter & Bobot) ===')
for d in details:
    if 'Conv1' in d['name']:
        print(f"Index {d['index']}: {d['name']} -> Shape: {d['shape']}")

print('\n=== 4. BLOK INVERTED RESIDUAL (Expand, Depthwise, Project) ===')
for d in details:
    if 'block_1_' in d['name'] or 'block_16_' in d['name']:
        if any(x in d['name'] for x in ['expand', 'depthwise', 'project']):
            print(f"Index {d['index']}: {d['name'][:70]}... -> Shape: {d['shape']}")

print('\n=== 5. GLOBAL AVERAGE POOLING ===')
for d in details:
    if 'global_average_pooling' in d['name']:
        print(f"Index {d['index']}: {d['name']} -> Shape: {d['shape']}")

print('\n=== 6. CLASSIFICATION HEAD (Dense 6 Output) ===')
for d in details:
    if 'predictions' in d['name']:
        print(f"Index {d['index']}: {d['name']} -> Shape: {d['shape']}")

print('\n=== 7. TENSOR OUTPUT AKHIR ===')
for out in interp.get_output_details():
    print(f"Name: {out['name']}, Shape: {out['shape']}, Dtype: {out['dtype']}")
