import React, { useId } from 'react';

interface TraffixLogoProps {
  className?: string;
}

export const TraffixLogo: React.FC<TraffixLogoProps> = ({ className = 'h-10 w-10' }) => {
  const uid = useId().replace(/:/g, '');
  const bgId = `traffix-bg-${uid}`;
  const roadId = `traffix-road-${uid}`;
  const clipId = `traffix-clip-${uid}`;

  return (
    <svg
      xmlns="http://www.w3.org/2000/svg"
      viewBox="0 0 128 128"
      fill="none"
      className={className}
      role="img"
      aria-label="TRAFFIX Logo"
    >
      <defs>
        <linearGradient id={bgId} x1="16" y1="6" x2="112" y2="124" gradientUnits="userSpaceOnUse">
          <stop offset="0%" stopColor="#FF9500" />
          <stop offset="55%" stopColor="#F97316" />
          <stop offset="100%" stopColor="#EA580C" />
        </linearGradient>
        <linearGradient id={roadId} x1="36" y1="126" x2="112" y2="56" gradientUnits="userSpaceOnUse">
          <stop offset="0%" stopColor="#071630" />
          <stop offset="100%" stopColor="#13294B" />
        </linearGradient>
        <clipPath id={clipId}>
          <rect x="2" y="2" width="124" height="124" rx="30" />
        </clipPath>
      </defs>

      <g clipPath={`url(#${clipId})`}>
        {/* Orange Rounded Squircle Background */}
        <rect x="2" y="2" width="124" height="124" rx="30" fill={`url(#${bgId})`} />

        {/* Subtle Top Gloss */}
        <ellipse cx="64" cy="14" rx="58" ry="26" fill="#FFFFFF" fillOpacity="0.12" />

        {/* V2V Wireless Signal Arcs */}
        <path
          d="M 41 25.5 A 34 34 0 0 1 87 25.5"
          stroke="#FFFFFF"
          strokeWidth="6.2"
          strokeLinecap="round"
        />
        <path
          d="M 48.8 33.8 A 23 23 0 0 1 79.2 33.8"
          stroke="#FFFFFF"
          strokeWidth="5.8"
          strokeLinecap="round"
        />
        <path
          d="M 56.2 42.2 A 12 12 0 0 1 71.8 42.2"
          stroke="#FFFFFF"
          strokeWidth="5.4"
          strokeLinecap="round"
        />

        {/* Sweeping Curved Highway Border */}
        <path
          d="M 0 120 C 52 112, 95 95, 97 75 C 99 61, 86 54, 70 51 C 98 51, 123 61, 123 82 C 123 105, 98 121, 74 128 L 0 128 Z"
          fill="#FFFFFF"
        />

        {/* Deep Navy Curved Asphalt */}
        <path
          d="M 10 128 C 59 116, 102 98, 104 76 C 105 62, 92 55, 76 52 C 97 53, 117 63, 117 82 C 117 103, 93 119, 62 128 Z"
          fill={`url(#${roadId})`}
        />

        {/* White Dashed Highway Centerline */}
        <path
          d="M 35 127 C 78 114, 110.5 96, 110.5 78.5 C 110.5 65.5, 98.5 57.5, 83.5 54"
          stroke="#FFFFFF"
          strokeWidth="3.2"
          strokeLinecap="round"
          strokeDasharray="9 8"
        />

        {/* Connected Car Front Silhouette */}
        <g>
          <rect x="14.5" y="63.5" width="8.5" height="5.2" rx="2.6" fill="#FFFFFF" />
          <rect x="73" y="63.5" width="8.5" height="5.2" rx="2.6" fill="#FFFFFF" />

          <rect x="21.5" y="84" width="11.5" height="14" rx="4" fill="#FFFFFF" />
          <rect x="63" y="84" width="11.5" height="11" rx="4" fill="#FFFFFF" />

          <path
            d="M 32 49.5
               L 64 49.5
               C 68 49.5, 70.5 51.8, 72 55.8
               L 75.5 66
               C 78.2 67.5, 79.5 70.2, 79.5 73.5
               L 79.5 84.5
               C 79.5 88.8, 76.2 91.5, 71.5 91.5
               L 24.5 91.5
               C 19.8 91.5, 16.5 88.8, 16.5 84.5
               L 16.5 73.5
               C 16.5 70.2, 17.8 67.5, 20.5 66
               L 24 55.8
               C 25.5 51.8, 28 49.5, 32 49.5 Z"
            fill="#FFFFFF"
          />

          {/* Windshield */}
          <path
            d="M 33.5 54
               L 62.5 54
               C 64.8 54, 66.2 55.2, 67 57.5
               L 69.8 65.5
               L 26.2 65.5
               L 29 57.5
               C 29.8 55.2, 31.2 54, 33.5 54 Z"
            fill={`url(#${bgId})`}
          />

          {/* Headlights */}
          <path
            d="M 22.5 73.5 C 25.5 73, 30.5 74.2, 32.5 76.6 C 33.4 77.7, 32.6 79.6, 30.8 79.8 L 24.2 79.4 C 22 79.2, 20.8 77.6, 21 75.6 C 21.1 74.4, 21.7 73.7, 22.5 73.5 Z"
            fill={`url(#${bgId})`}
          />
          <path
            d="M 73.5 73.5 C 70.5 73, 65.5 74.2, 63.5 76.6 C 62.6 77.7, 63.4 79.6, 65.2 79.8 L 71.8 79.4 C 74 79.2, 75.2 77.6, 75 75.6 C 74.9 74.4, 74.3 73.7, 73.5 73.5 Z"
            fill={`url(#${bgId})`}
          />

          {/* Front Grille */}
          <path
            d="M 38.5 76.5 L 57.5 76.5 C 59.4 76.5, 60.4 78.2, 59.5 79.8 L 57.2 83.2 C 56.4 84.4, 55.2 85, 53.8 85 L 42.2 85 C 40.8 85, 39.6 84.4, 38.8 83.2 L 36.5 79.8 C 35.6 78.2, 36.6 76.5, 38.5 76.5 Z"
            fill={`url(#${bgId})`}
          />
        </g>
      </g>
    </svg>
  );
};
