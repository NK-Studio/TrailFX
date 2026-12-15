/*
Trail 컴포넌트가 Tiling 으로 설정되어야함. (그래야 스크롤을 위한 UV가 Trail 세그먼트 크기와 상관 없이 일정하게 나옴)
*/

Shader "Universal Render Pipeline/TrailFX/MoveToTrailUV_AlphaBLend"
{
    Properties
    {
        _MainTex("Main Texture (RGBA)", 2D) = "white" {}
        _MainTexAPow("MainTex AlphaGamma", Float) = 1
        _SoftAlpha("Soft Alpha", Range(0, 1)) = 1
        _TintTex("Tint Texture (RGB)", 2D) = "white" {}
        _MainScrollSpeedU("Main Scroll U Speed", Float) = 10
        _MainScrollSpeedV("Main Scroll V Speed", Float) = 0
    }
    SubShader
    {
        Tags
        {
            "RenderType" = "Transparent"
            "Queue" = "Transparent"
            "RenderPipeline" = "UniversalPipeline"
            "UniversalMaterialType" = "Unlit"
            "IgnoreProjector" = "True"
            "PreviewType" = "Plane"
        }
        LOD 100

        Blend SrcAlpha OneMinusSrcAlpha // Traditional transparency
        ZWrite Off

        Pass
        {
            Name "Unlit"

            HLSLPROGRAM
            #pragma target 2.0
            #pragma vertex vert
            #pragma fragment frag

            #pragma multi_compile_fog
            #pragma multi_compile_instancing

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

            struct Attributes
            {
                float4 positionOS : POSITION;
                float2 uv : TEXCOORD0;
                half4 color : COLOR;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            struct Varyings
            {
                float4 positionHCS : SV_POSITION;
                float2 uv : TEXCOORD0;
                half fogFactor : TEXCOORD1;
                half4 color : COLOR;
                UNITY_VERTEX_INPUT_INSTANCE_ID
                UNITY_VERTEX_OUTPUT_STEREO
            };

            TEXTURE2D(_MainTex);
            SAMPLER(sampler_MainTex);
            TEXTURE2D(_TintTex);
            SAMPLER(sampler_TintTex);

            CBUFFER_START(UnityPerMaterial)
                float4 _MainTex_ST;
                half _MainTexAPow;
                half _SoftAlpha;
                float _MainScrollSpeedU;
                float _MainScrollSpeedV;

                // MoveToMaterialUV 스크립트에서 전달받는 UV 스크롤 값.
                // 프로퍼티에는 일부러 넣지 않음. 프로퍼티에 넣을 경우 에디터에서 미리보기로 전달되는 값들이 계속 재질 버전 변경으로 인식되어서 프로퍼티 없이 작동하는 방식으로 제작
                float _MoveToMaterialUV;
            CBUFFER_END

            Varyings vert(Attributes IN)
            {
                Varyings o = (Varyings)0;
                UNITY_SETUP_INSTANCE_ID(IN);
                UNITY_TRANSFER_INSTANCE_ID(IN, o);
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);

                VertexPositionInputs vertexInput = GetVertexPositionInputs(IN.positionOS.xyz);
                o.positionHCS = vertexInput.positionCS;
                o.uv = TRANSFORM_TEX(IN.uv, _MainTex);
                o.uv.x -= frac(_Time.x * _MainScrollSpeedU) + _MoveToMaterialUV;
                o.uv.y -= frac(_Time.x * _MainScrollSpeedV);
                o.color = IN.color;
                o.fogFactor = ComputeFogFactor(vertexInput.positionCS.z);
                return o;
            }

            half4 frag(Varyings IN) : SV_Target
            {
                UNITY_SETUP_INSTANCE_ID(IN);
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(IN);

                half4 mainTex = SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, IN.uv);

                // 메인 텍스쳐 가공
                mainTex.a = pow(abs(mainTex.a), _MainTexAPow);
                half toonAlpha = saturate((mainTex.a - (1 - IN.color.a)) / max(_SoftAlpha, HALF_MIN)); // _SoftAlpha 0일 때 0 나눗셈 방지
                half alpha = mainTex.a * IN.color.a;
                half alphaMix = lerp(alpha, toonAlpha, IN.color.a);

                half4 tintCol = SAMPLE_TEXTURE2D(_TintTex, sampler_TintTex, half2(alphaMix, 0.5));

                half4 col;
                col.rgb = lerp(tintCol.rgb * mainTex.rgb, tintCol.rgb, IN.color.a);
                col.rgb *= IN.color.rgb;
                col.a = alphaMix;

                col.rgb = MixFog(col.rgb, IN.fogFactor);
                return col;
            }
            ENDHLSL
        }
    }
    FallBack "Hidden/Universal Render Pipeline/FallbackError"
}
